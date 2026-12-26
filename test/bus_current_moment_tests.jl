# BranchFlowSDP's dispatch secants and joint bus current moments must contain
# the lift of every AC-feasible point, and may only strengthen the bound.
using Test, FormulationLab, Clarabel, Ipopt, JuMP, LinearAlgebra
isdefined(@__MODULE__,:linivr_case) || include("../examples/linivr_cases.jl")

# Lift voltages and element currents (SI) into the model and return the largest
# constraint violation. Unknown auxiliaries come from linear least squares.
function _bcm_violation(b,v,i)
    vb,ib=b.voltage_base,b.current_base;net=b.network;bindings=Tuple{Any,Any}[]
    V(bus)=[get(v,(bus,String(t)),0.0im)/vb for t in net["bus"][bus]["terminal_names"]]
    bind!(M,x,y)=for p in axes(M,1),q in axes(M,2);push!(bindings,(M[p,q],x[p]*conj(y[q])));end
    for (bus,W) in b.voltage_moments;bind!(W,V(bus),V(bus));end
    for e in b.edge_records
        Is=e.Z\(V(e.parent)-V(e.child));bind!(e.S,V(e.parent),Is);bind!(e.L,Is,Is)
    end
    for r in b.component_records
        if r.law==:fixed_voltage
            for (x,y) in zip(r.current,i[(r.family,r.id)]./ib);push!(bindings,(x,y));end
        elseif r.J!==nothing
            J=i[(r.family,r.id)][1:size(r.J,1)]./ib;bind!(r.C,V(r.bus),J);bind!(r.J,J,J)
        end
    end
    lines=Dict(e.id=>e for e in b.edge_records)
    for m in get(b.model.ext,:bus_current_moments,())
        u=map(m.elements) do (kind,id)
            kind in (:line_parent,:line_child) || return i[(kind,id)]./ib
            e=lines[id];Is=e.Z\(V(e.parent)-V(e.child))
            kind==:line_parent ? Is+e.Yp*V(e.parent) : -Is+e.Yc*V(e.child)
        end
        y=[e==0 ? V(m.bus)[k] : u[e][k] for (e,k) in m.y];bind!(m.H,y,y)
    end
    for (F,S) in list_of_constraint_types(b.model), ref in all_constraints(b.model,F,S)
        S<:MOI.EqualTo && (c=constraint_object(ref);push!(bindings,(c.func,c.set.value)))
    end
    values,residual=FormulationLab._audit_affine_point(b.model,bindings)
    report=primal_feasibility_report(b.model,values;atol=0.0)
    box=b.model.ext[:oa_entry_box]
    outside=maximum(((lo,hi)=box[v];max(lo-values[v],values[v]-hi)/max(1.0,abs(lo),abs(hi))) for v in keys(box))
    (violation=max(residual,maximum(Base.values(report);init=0.0)),outside)
end

@testset "BranchFlowSDP bus current moments and secants contain AC points" begin
    for segments in (2,3), der in (false,true)
        net=linivr_case(;segments)
        if der   # curtailable generation: the P/Q box contains zero
            ld=first(values(net["load"]))
            net["generator"]=Dict{String,Any}("g"=>Dict{String,Any}("bus"=>ld["bus"],
                "terminal_map"=>copy(ld["terminal_map"]),"configuration"=>ld["configuration"],
                "p_min"=>zeros(3),"p_max"=>fill(4e3,3),"q_min"=>fill(-1e3,3),"q_max"=>fill(1e3,3)))
        end
        ex=build_ivr_nlp_opf(net,Ipopt.Optimizer;options=IVRNLPOptions(s_base=1e4,objective=:source_import))
        r=FormulationLab.solve_ivr_nlp_opf(ex;solver_options=(print_level=0,tol=1e-10,constr_viol_tol=1e-10,bound_relax_factor=0.0))
        @test r.solve.optimal
        bounds=Float64[]
        for (secants,moments) in ((false,false),(true,false),(true,true))
            b=build_branch_flow_sdp(net,Clarabel.Optimizer;options=BranchFlowSDPOptions(s_base=1e4,
                objective=:source_import,dispatch_secants=secants,bus_current_moments=moments))
            d=b.numerical_diagnostics
            @test (d[:dispatch_secants]>0)==secants
            @test (d[:bus_current_moments].applied>0)==moments
            lifted=_bcm_violation(b,r.voltage_candidate,r.current_candidate)
            @test lifted.violation<1e-6
            @test lifted.outside<1e-8                       # the entry box holds the lift
            s=solve_branch_flow_sdp(b;solver_options=(verbose=false,))
            @test s.solve.has_primal
            safe=s.numerical_diagnostics[:safe_bound]
            @test safe!==nothing && safe.finite
            push!(bounds,safe.bound)
        end
        @test all(<=(r.objective+1e-7*abs(r.objective)),bounds)
        @test all(>=(r.objective-1e-3*abs(r.objective)-3.0),bounds) # near-exact on these feeders
    end
end
