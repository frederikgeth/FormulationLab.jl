"""Current–voltage SDP with Clarabel and dense reference profiles; a relaxation, with no rank-one constraint.

Supports static AC lines, sources, loads, generators, inverters, shunts,
capacitors, switches, and fixed-tap transformers/regulators, including general
multiwinding units and explicit neutrals. Nonlinear load laws use additional
power-cone envelopes. Controls are not evaluated. `s_base` is in VA.
`lnc=:lines` enables derived line-voltage cuts; `:off` is the default.
`voltage_lncs` adds explicit domains/cuts independently of that setting.
A zone without a path to earth gets one terminal as voltage reference if no limit,
power or cost depends on its voltage to ground (`numerical_diagnostics[:pinned_references]`).
`port_rlt=true` derives voltage-current RLT/LNC cuts from finite P/Q boxes that
exclude the origin and from matching physical voltage bounds.
`basis=:auto` uses guarded structural physical elimination up to 32 independent
coordinates and a sparse basis above that (QR, or pivoted LU where QR amplifies
round-off); `:physical` retains the legacy basis.
`clique_merge=:cost` uses a reduced-rank cone/separator cost surrogate instead
of the default original-coordinate size heuristic. `clique_size` then caps
the reduced order of proposed merges (default 12 instead of 32).
`chordal_ordering` selects minimum-degree (default) or minimum-fill elimination
for the chordal extension of the aggregate moment sparsity graph.
`delta_dispatch` selects what the P/Q/S/I limits and costs of a three-terminal
delta generator apply to: `:coil` (default, coil powers and currents, the
convention of IVRNLP, LinIVR and BMOPFTools) or `:conductor` (conductor powers
and currents, the default before December 2026). `ibr_delta_dispatch` does the
same for three-leg inverters (default `:conductor`, which IVRNLP also uses;
LinIVR uses coils). The conventions define different OPF problems, so the
defaults are those of IVRNLP. Results record the conventions in
`numerical_diagnostics`, and validation and export read them from there.
`clique_coordinates` chooses the independent coordinates of each clique's local
moment: `:pivoted` (default, column-pivoted QR), `:voltages_first` or
`:currents_first` (experimental; they prefer voltage or current coordinates and
complete the set with the others). In exact arithmetic the choice does not
change the relaxation; it changes the coordinates the solver works in.
`consistency` chooses how chordal cliques agree on their overlaps: `:local`
(linking rows, the default above 32 coordinates), `:shared` (one global matrix)
or `:substituted` (a child's separator entries are its parent's expressions;
cliques whose coordinate map would exceed `clique_map_limit` keep linking rows).
All three describe the same relaxation; `:substituted` is meant for the explicit
dual of `sdp_lower_bound`.
`dispatch_secants` adds valid rows per phase that limit the squared current
of generators, sources and constant-power loads as a function of the dispatch,
also where the P/Q box contains zero and `port_rlt` does not apply.
For chordal models, `kcl_split_size` replaces a high-degree nodal balance by an
exact tree of auxiliary partial-current balances. This limits the support of
each homogeneous equation without changing the electrical state projection.
The Clarabel profile uses `state_scaling=:voltage_region` to precondition
electrical elimination; `:global` retains the previous coordinates.
`:ampacity` (opt-in) also takes the current unit of each low-voltage zone behind
an isolating transformer from its line and switch ratings instead of `s_base`;
it is meant for MV/LV networks with a medium-voltage `s_base`. Outputs
and physical bounds keep their original units. Cost merging is experimental;
both transformations preserve the SDP.
"""
Base.@kwdef struct SDPOptions
    audit::Bool = false
    bound_sweeps::Int = 8
    profile::Symbol = :clarabel
    decomposition::Symbol = profile==:clarabel ? :auto : :dense
    s_base::Float64 = 1e4
    objective::Symbol = :cost
    basis::Symbol = profile==:clarabel ? :auto : :orthonormal
    cone::Symbol = profile==:clarabel ? :real : :hermitian
    shunt_coordinates::Symbol = profile==:clarabel ? :current : :admittance
    scale_objective::Bool = profile==:clarabel
    current_bounds::Bool = profile==:clarabel
    preprocess::Bool = profile==:clarabel
    clique_merge::Symbol = :size
    clique_size::Int = clique_merge==:cost ? 12 : 32
    clique_overlap_weight::Float64 = 1.0
    chordal_ordering::Symbol = :minimum_degree
    clique_coordinates::Symbol = :pivoted
    delta_dispatch::Symbol = :coil
    ibr_delta_dispatch::Symbol = :conductor
    kcl_split_size::Int = 6
    state_scaling::Symbol = profile==:clarabel ? :voltage_region : :global
    consistency::Symbol = :auto
    clique_map_limit::Float64 = 20.0
    recovery::Symbol = profile==:clarabel ? :anchor : :dominant
    lnc::Symbol = :off
    voltage_lncs::Vector{VoltageLNC} = VoltageLNC[]
    port_rlt::Bool = true
    dispatch_secants::Bool = true
end

struct SDPInapplicableError <: Exception
    code::String
    message::String
end
Base.showerror(io::IO, e::SDPInapplicableError) = print(io, e.code, ": ", e.message)
_sdp_refuse(message) = throw(SDPInapplicableError("E.SDP.UNSUPPORTED", message))
const _SDPRow = Dict{Int,ComplexF64}
_sdp_e(i) = i == 0 ? _SDPRow() : _SDPRow(i => 1)
function _sdp_add!(a, b, scale=1)
    for (k,v) in b
        a[k] = get(a,k,0.0im) + scale*v
        iszero(a[k]) && delete!(a,k)
    end
    a
end

# A single KCL row at a high-degree bus creates a clique containing every
# incident current. Replace only that row by an equivalent balanced aggregation
# tree. Every auxiliary coordinate is a partial current sum; eliminating the
# auxiliaries recovers the original row exactly.
function _sdp_split_zero!(equations, row, newvar, max_support)
    length(row) <= max_support && (push!(equations, row); return 0)
    nodes = [_SDPRow(i => c) for (i, c) in sort!(collect(row); by=first)]
    auxiliaries = 0
    while length(nodes) > max_support
        reduced = _SDPRow[]
        for offset in 1:max_support-1:length(nodes)
            group = nodes[offset:min(offset + max_support - 2, length(nodes))]
            if length(group) == 1
                push!(reduced, only(group))
                continue
            end
            aggregate = _SDPRow()
            for node in group
                _sdp_add!(aggregate, node)
            end
            auxiliary = newvar()
            _sdp_add!(aggregate, _sdp_e(auxiliary), -1)
            push!(equations, aggregate)
            push!(reduced, _sdp_e(auxiliary))
            auxiliaries += 1
        end
        nodes = reduced
    end
    final = _SDPRow()
    for node in nodes
        _sdp_add!(final, node)
    end
    push!(equations, final)
    auxiliaries
end

function _sdp_fields(data, allowed, label; matrix=())
    for key in keys(data)
        key in allowed && continue
        matched = false
        for prefix in matrix
            startswith(key,prefix) || continue
            suffix = key[length(prefix)+1:end]
            indices = match(r"^(\d+)_(\d+)$",suffix)
            if indices !== nothing && all(x -> parse(Int,x)>0, indices.captures)
                matched = true
                break
            end
        end
        matched && continue
        _sdp_refuse("$label field '$key' is not implemented by IVRSDP")
    end
end

function _sdp_check(net)
    tables = ("bus", "line", "linecode", "load", "generator", "voltage_source", "shunt", "transformer", "switch", "capacitor", "ibr", "control_profile")
    for (key,value) in net
        key in tables && continue
        key in ("name", "meta", "terminal_conventions", "_meta", "extras", "wire_data", "line_geometry") && continue
        isempty(value) || _sdp_refuse("table '$key' is not implemented by IVRSDP")
    end
    for (subtype,table) in get(net,"transformer",Dict())
        subtype in (_SDP_TRANSFORMERS...,"n_winding") || _sdp_refuse("transformer/$subtype is not implemented")
        for (id,d) in table
            subtype=="n_winding" ? _sdp_nwinding_plan(net,id,d) : _sdp_transformer_plan(subtype,d,"transformer/$subtype/$id")
            _sdp_check_regulator_coil(net,subtype,d,"transformer/$subtype/$id")
        end
    end
    !isempty(get(net,"voltage_source",Dict())) || _sdp_refuse("at least one voltage source is required")
    for (id,b) in get(net,"bus",Dict())
        _sdp_fields(b,("terminal_names","perfectly_grounded_terminals","neutral_terminal","v_min","v_max","vn_max","vpn_min","vpn_max","vpp_min","vpp_max","vpos_min","vpos_max","vneg_max","vzero_max","v_declared","latitude","longitude"),"bus/$id")
        # Descriptive fields do not synthesize bounds, change source phasors
        # or determine the model's voltage base.
        for (field,lo,hi) in (("v_declared",0.,Inf),("latitude",-90.,90.),("longitude",-180.,180.))
            haskey(b,field) || continue
            value=b[field]
            valid=value isa Real && !(value isa Bool) && isfinite(value) && lo<=value<=hi &&
                (field!="v_declared" || value>0)
            valid || _sdp_refuse("bus/$id invalid $field annotation")
        end
        tm = b["terminal_names"]
        !isempty(tm) && allunique(tm) || _sdp_refuse("bus/$id has empty or repeated terminals")
        all(t -> t in tm, get(b,"perfectly_grounded_terminals",[])) || _sdp_refuse("bus/$id has an undeclared ground terminal")
    end
    for (id,l) in get(net,"line",Dict())
        _sdp_fields(l,("bus_from","bus_to","terminal_map_from","terminal_map_to","linecode","length","i_max","s_max"),"line/$id";matrix=("R_series_","X_series_","G_from_","B_from_","G_to_","B_to_"))
        coded = haskey(l,"linecode")
        inline = haskey(l,"R_series_1_1") || haskey(l,"X_series_1_1")
        coded != inline || _sdp_refuse("line/$id must declare exactly one impedance source")
        coded && !haskey(get(net,"linecode",Dict()),l["linecode"]) &&
            _sdp_refuse("line/$id references an unknown linecode")
    end
    for (id,l) in get(net,"linecode",Dict())
        _sdp_fields(l,("i_max","s_max","source","line_geometry","derivation"),"linecode/$id";matrix=("R_series_","X_series_","G_from_","B_from_","G_to_","B_to_"))
    end
    for family in ("load","generator","voltage_source")
        allowed = family == "load" ? ("bus","terminal_map","configuration","model","p_nom","q_nom","v_nom","alpha_z","alpha_i","alpha_p","beta_z","beta_i","beta_p","gamma_p","gamma_q") :
            family == "generator" ? ("bus","terminal_map","configuration","p_min","p_max","q_min","q_max","s_max","i_max","cost","energy_cost_rate","_slack") :
            ("bus","terminal_map","configuration","v_magnitude","v_angle","p_min","p_max","q_min","q_max","s_max","i_max","cost","energy_cost_rate")
        for (id,d) in get(net,family,Dict())
            _sdp_fields(d,allowed,"$family/$id")
            family=="generator" && haskey(d,"_slack") && !(d["_slack"] isa Bool) &&
                _sdp_refuse("generator/$id _slack annotation must be Boolean")
            family == "load" && lowercase(get(d,"model","constant_power")) ∉ ("constant_power","constant_impedance","constant_current","zip","exponential") &&
                _sdp_refuse("load/$id voltage law is not implemented")
        end
    end
    for (id,s) in get(net,"shunt",Dict())
        _sdp_fields(s,("bus","terminal_map"),"shunt/$id";matrix=("G_","B_"))
    end
end

struct SDPBuild
    model::JuMP.Model
    moment::Any
    nullspace::Matrix{ComplexF64}
    voltage_indices::Dict{Tuple{String,String},Int}
    powers::Dict{Tuple{Symbol,String},Vector{Any}}
    network::Dict{String,Any}
    options::SDPOptions
    voltage_base::Float64
    anchor::Int
    anchor_voltage::ComplexF64
    omitted_controls::Vector{String}
    load_envelopes::Vector{String}
    lnc_diagnostics::Vector{LNCDiagnostic}
    objective_scale::Float64
    numerical_diagnostics::Dict{Symbol,Any}
end

"""Build the dense IVRSDP reference, eliminating homogeneous electrical equalities.

For the scaled electrical state z=[v;i], A*z=0 is eliminated as z=N*y.
The model uses H ≽ 0 in place of y*yᴴ. Thus every rank-one feasible electrical
state lifts to a feasible SDP point. Fixed source phasor ratios are in A; one
source magnitude anchors the lifted model. No neutral is Kron-reduced.
"""
function build_sdp_opf(input, optimizer=default_sdp_optimizer(); options::SDPOptions=SDPOptions(), _soc=nothing)
    options.bound_sweeps>=0 || throw(ArgumentError("bound_sweeps must be nonnegative"))
    options.profile in (:clarabel,:reference) || throw(ArgumentError("unknown SDP profile"))
    isfinite(options.s_base) && options.s_base > 0 || throw(ArgumentError("s_base must be positive and finite"))
    options.objective in (:cost,:source_import,:feasibility) || throw(ArgumentError("unknown SDP objective"))
    options.lnc in (:off,:lines) || throw(ArgumentError("lnc must be :off or :lines"))
    options.decomposition in (:auto,:dense,:chordal) || throw(ArgumentError("unknown SDP decomposition"))
    options.consistency in (:auto,:local,:shared,:substituted) || throw(ArgumentError("unknown clique consistency"))
    options.clique_map_limit>=1 || throw(ArgumentError("clique_map_limit must be at least 1"))
    options.clique_size>=1 || throw(ArgumentError("clique_size must be positive"))
    options.clique_merge in (:size,:cost) || throw(ArgumentError("unknown clique merge policy"))
    options.delta_dispatch in (:conductor,:coil) || throw(ArgumentError("unknown delta dispatch convention"))
    options.ibr_delta_dispatch in (:conductor,:coil) || throw(ArgumentError("unknown IBR delta dispatch convention"))
    options.clique_coordinates in (:pivoted,:voltages_first,:currents_first) ||
        throw(ArgumentError("unknown clique coordinate policy"))
    options.chordal_ordering in (:minimum_degree,:minimum_fill) ||
        throw(ArgumentError("unknown chordal ordering"))
    isfinite(options.clique_overlap_weight) && options.clique_overlap_weight>=0 || throw(ArgumentError("clique_overlap_weight must be finite and nonnegative"))
    options.kcl_split_size>=3 || throw(ArgumentError("kcl_split_size must be at least 3"))
    options.state_scaling in (:global,:voltage_region,:ampacity) || throw(ArgumentError("unknown state scaling"))
    options.recovery in (:anchor,:dominant) || throw(ArgumentError("unknown SDP recovery"))
    options.basis in (:auto,:orthonormal,:physical,:physical_sparse,:sparse) || throw(ArgumentError("unknown SDP basis"))
    options.cone in (:hermitian,:real) || throw(ArgumentError("unknown SDP cone"))
    options.shunt_coordinates in (:admittance,:current) || throw(ArgumentError("unknown shunt coordinates"))
    net = _l3f_input(input)
    _sdp_check(net)
    electrical = _ivr_electrical_data(net; s_base=options.s_base,
        shunt_coordinates=options.shunt_coordinates, line_records=options.lnc==:lines,
        delta_dispatch=options.delta_dispatch, ibr_delta_dispatch=options.ibr_delta_dispatch)
    (; voltage, equations, kcl, devices, limits, lnc_lines, terminal_rows,
       values_for, coordinate_count, newvar, fixed_source_coordinates,
       vs, anchor_k, anchor, source_v, vb, sb, ib, zb) = electrical
    fixed_physical=Dict(k=>v*vb for (k,v) in fixed_source_coordinates)
    declared_voltage_range=_sdp_voltage_ranges(net,terminal_rows,fixed_physical)
    range_pu,bound_info=_sdp_bound_profile(net,terminal_rows,fixed_source_coordinates,
        vcat(equations,collect(values(kcl))),devices,limits,coordinate_count[],vb,ib;sweeps=options.bound_sweeps)
    voltage_range(row)=begin
        lo,hi=declared_voltage_range(row);a,b=range_pu(row)
        (max(lo,a*vb),min(hi,b*vb))
    end
    derived=options.current_bounds ? _sdp_current_bounds(devices,limits,voltage_range) : []
    neutral_map=_kr_neutral_map(net)
    pins=_sdp_floating_zones(net,voltage,neutral_map,vcat(equations,collect(values(kcl))),devices,limits,
        bus->_sdp_voltage_maps(net,bus,terminal_rows;neutral=get(neutral_map,bus,nothing)),
        row->(r=declared_voltage_range(row);r[1]>0 || isfinite(r[2])),fixed_source_coordinates,
        [_lnc_row(u,voltage) for spec in options.voltage_lncs for u in (spec.u,spec.v)])
    for pin in pins;push!(equations,_sdp_e(pin.coordinate));end
    # Exact zero upper bounds expose a face of the PSD cone. Eliminate the
    # corresponding linear state maps before lifting, including sequence maps.
    face_rows=0
    for (bus,_) in net["bus"], rows in values(_sdp_voltage_maps(net,bus,terminal_rows;neutral=get(neutral_map,bus,nothing))), row in rows
        _,hi=voltage_range(row)
        if iszero(hi) && !isempty(row)
            push!(equations,copy(row));face_rows+=1
        end
    end
    for (v,i,d) in limits
        imax=values_for(d,"i_max",length(i))
        imax===nothing && continue
        for k in eachindex(i)
            if iszero(imax[k]) && !isempty(i[k]);push!(equations,copy(i[k]));face_rows+=1;end
        end
    end
    for (i,imax,_) in derived
        if iszero(imax) && !isempty(i);push!(equations,copy(i));face_rows+=1;end
    end
    kcl_rows=collect(values(kcl))
    max_kcl_support=maximum(length,kcl_rows;init=0)
    split_kcl_rows=0;kcl_auxiliaries=0
    for row in kcl_rows
        if options.decomposition!=:dense && length(row)>options.kcl_split_size
            split_kcl_rows+=1
            kcl_auxiliaries+=_sdp_split_zero!(equations,row,newvar,options.kcl_split_size)
        else
            push!(equations,row)
        end
    end
    A=zeros(ComplexF64,length(equations),coordinate_count[])
    for (r,row) in enumerate(equations), (c,value) in row;A[r,c]=value;end
    # Per-coordinate magnitude bounds of AC-feasible states (safe-bound entry box
    # only): electrical equations, voltage limits, current limits and fixed
    # sources. Each per-unit limit is rounded upward (`_sdp_up`); that these rows
    # follow from the network data is not verified.
    magrows=Any[(row,0.0) for row in equations]
    for (bus,_) in net["bus"], rows in values(_sdp_voltage_maps(net,bus,terminal_rows;neutral=get(neutral_map,bus,nothing))), row in rows
        isempty(row) && continue
        _,hi=voltage_range(row);isfinite(hi) && push!(magrows,(row,_sdp_up(hi/vb,1)))
    end
    for (v,i,d) in limits
        imax=values_for(d,"i_max",length(i));imax===nothing && continue
        for k in eachindex(i);isempty(i[k]) || push!(magrows,(i[k],_sdp_up(imax[k]/ib,1)));end
    end
    for (i,imax,_) in derived;isempty(i) || push!(magrows,(i,_sdp_up(imax/ib,1)));end
    # Row equilibration affects neither the nullspace nor the feasible set.
    for r in axes(A,1)
        scale=norm(A[r,:]);iszero(scale) || (A[r,:]./=scale)
    end
    diagnostics=Dict{Symbol,Any}(:delta_dispatch=>options.delta_dispatch,:ibr_delta_dispatch=>options.ibr_delta_dispatch,:basis=>options.basis,:cone=>options.cone,
        :decomposition=>options.decomposition,:state_dimension=>size(A,2),
        :bound_report=>bound_info,:face_equations=>face_rows,:derived_current_bounds=>length(derived),
        :max_kcl_support=>max_kcl_support,:split_kcl_rows=>split_kcl_rows,
        :kcl_auxiliary_coordinates=>kcl_auxiliaries,:kcl_split_size=>options.kcl_split_size)
    diagnostics[:port_rlt_diagnostics]=NamedTuple[];diagnostics[:dispatch_secants]=0
    diagnostics[:load_envelope_secant_diagnostics]=NamedTuple[]
    scales,scaling_info=_sdp_state_scales(net,voltage,devices,limits,size(A,2),vb,options.state_scaling;ib)
    diagnostics[:state_scaling]=scaling_info
    model=optimizer===nothing || optimizer isa _SDPDefaultOptimizer ? JuMP.Model() : JuMP.Model(optimizer)
    _soc===nothing || (model.ext[:soc_policy]=_soc)
    magnitude=_sdp_state_magnitudes(size(A,2),magrows,fixed_source_coordinates)
    model.ext[:sdp_magnitudes]=magnitude.magnitudes
    diagnostics[:magnitude_bounded]=count(isfinite,magnitude.magnitudes)
    diagnostics[:magnitude_method]=magnitude.method
    diagnostics[:pinned_references]=[pin.reference for pin in pins]
    diagnostics[:missing_limits]=_sdp_missing_limits(magnitude.directions,voltage,devices)
    model.ext[:state_channels]=devices
    model.ext[:floating_zones]=pins
    if options.audit
        model.ext[:ac_audit]=(equations=A,devices=deepcopy(devices),limits=deepcopy(limits),
            voltage=copy(voltage),real_embeddings=Any[],envelopes=Any[])
    end
    if options.decomposition==:dense
        N=_sdp_scaled_basis(A,options.basis,scales;diagnostics)
        size(N,2)>0 || _sdp_refuse("electrical equations leave no nonzero source state")
        diagnostics[:basis]=options.basis==:auto ? (size(N,2)<=32 ? :physical_sparse : :sparse) : options.basis
        diagnostics[:electrical_residual]=norm(A*N,Inf)
        diagnostics[:reduced_dimension]=size(N,2)
        H=_sdp_psd(model,size(N,2),options.cone;bound=_sdp_reduced_bound(model,N))
    else
        supports=[collect(keys(row)) for row in equations]
        for (_,_,v,i,_) in devices, k in eachindex(v)
            push!(supports,union(collect(keys(v[k])),collect(keys(i[k]))))
        end
        for (v,i,_) in limits,k in eachindex(v)
            push!(supports,union(collect(keys(v[k])),collect(keys(i[k]))))
        end
        neutral_map=_kr_neutral_map(net)
        for (bus,_) in net["bus"], rows in values(_sdp_voltage_maps(net,bus,terminal_rows;neutral=get(neutral_map,bus,nothing))),row in rows
            push!(supports,collect(keys(row)))
        end
        for spec in options.voltage_lncs
            push!(supports,union(collect(keys(_lnc_row(spec.u,voltage))),collect(keys(_lnc_row(spec.v,voltage)))))
        end
        for line in lnc_lines
            push!(supports,unique([k for row in [line.vf;line.vt] for k in keys(row)]))
        end
        H,N=_sdp_sparse_moment(model,A,supports,options,diagnostics;scales,
            voltage_coordinates=Set{Int}(i for i in values(voltage) if i!=0))
    end
    # Entry box of the safe bound: :recorded when every PSD block got one,
    # :missing otherwise (the safe bound then relies on the model's own box).
    if _soc===nothing
        unboxed=get(model.ext,:sdp_unboxed_blocks,0)
        diagnostics[:safe_bound_box]=unboxed==0 ? :recorded : :missing
        diagnostics[:safe_bound_unboxed_blocks]=unboxed
    end
    lift(a,b)=_lnc_lift(H,N,a,b)
    _soc===nothing || _soc_physical!(model,lift,devices,limits,voltage,_soc)
    _soc===nothing || _soc_strengthen!(model,H,N,lift,devices,range_pu,sb,diagnostics,_soc;fixed=fixed_source_coordinates)
    @constraint(model,real(lift(vs[anchor_k],vs[anchor_k]))==abs2(source_v[anchor_k]/vb))
    _sdp_bus_limits!(model,net,terminal_rows,lift,vb;fixed=fixed_physical)
    powers=Dict{Tuple{Symbol,String},Vector{Any}}()
    objective=JuMP.AffExpr(0.0)
    for (family,id,v,i,d) in devices
        s=Any[lift(v[k],i[k]) for k in eachindex(v)];powers[(family,id)]=s;n=length(s)
        if family==:load
            _sdp_load_law!(model,net,id,d,v,s,lift,terminal_rows,vb,sb;voltage_range,
                skipped_secants=diagnostics[:load_envelope_secant_diagnostics])
            if options.dispatch_secants && _soc===nothing && lowercase(get(d,"model","constant_power"))=="constant_power"
                pn=_sdp_vector(d,"p_nom",n);qn=_sdp_vector(d,"q_nom",n)
                for k in 1:n
                    diagnostics[:dispatch_secants]+=_add_dispatch_secants!(model,
                        real(lift(v[k],v[k])),real(lift(i[k],i[k])),real(s[k]),imag(s[k]),
                        voltage_range(v[k])./vb,(pn[k],pn[k],qn[k],qn[k])./sb,Inf,Inf)
                end
            end
        elseif family==:ibr_internal
            if get(d,"dc_link_coupled",false)
                for (key,lower) in (("p_dc_min",true),("p_dc_max",false))
                    haskey(d,key) || continue
                    lim=_sdp_scalar(d,key)/sb
                    lower ? @constraint(model,sum(real,s)>=lim) : @constraint(model,sum(real,s)<=lim)
                end
            elseif any(haskey(d,k) for k in ("p_dc_min","p_dc_max"))
                _sdp_refuse("ibr/$id shared-link bounds require dc_link_coupled=true")
            end
            if get(d,"grid_forming",false)
                ref=_sdp_scalar(d,"v_ref_internal");ref>0 || _sdp_refuse("ibr/$id grid forming requires positive v_ref_internal")
                for u in v
                    # A filter-free PCC on a prescribed source already has its
                    # exact magnitude. Avoid duplicating that equality with
                    # independently rounded nullspace coefficients.
                    if all(haskey(fixed_source_coordinates,k) for k in keys(u))
                        known=sum((c*fixed_source_coordinates[k] for (k,c) in u);init=0.0im)
                        isapprox(abs2(known),(ref/vb)^2;rtol=1e-12,atol=0) && continue
                    end
                    @constraint(model,real(lift(u,u))==(ref/vb)^2)
                end
            elseif haskey(d,"v_ref_internal")
                _sdp_refuse("ibr/$id v_ref_internal requires grid_forming=true")
            end
        elseif family in (:generator,:voltage_source,:ibr)
            if family==:ibr
                if haskey(d,"p_avail")
                    avail=_sdp_scalar(d,"p_avail");avail>=0 || _sdp_refuse("ibr/$id negative availability")
                    @constraint(model,sum(real,s)<=avail/sb)
                end
            end
            boxes=Dict{Symbol,Any}()
            for (lowkey,highkey,active,name) in (("p_min","p_max",true,:p),("q_min","q_max",false,:q))
                low=family==:voltage_source ? get(d,lowkey,nothing) : values_for(d,lowkey,n);high=family==:voltage_source ? get(d,highkey,nothing) : values_for(d,highkey,n)
                boxes[name]=(low,high)
                for k in 1:n
                    f=active ? real(s[k]) : imag(s[k])
                    if low!==nothing && high!==nothing && low[k]==high[k]
                        # A fixed dispatch is one equality, avoiding a pair of
                        # opposing cone inequalities with no strict interior.
                        @constraint(model,f==low[k]/sb)
                    else
                        low===nothing || !isfinite(low[k]) || @constraint(model,f>=low[k]/sb)
                        high===nothing || !isfinite(high[k]) || @constraint(model,f<=high[k]/sb)
                    end
                end
            end
            if (options.port_rlt || options.dispatch_secants) &&
               family in (:generator,:voltage_source)
                pl,pu=boxes[:p];ql,qu=boxes[:q]
                if all(x->x!==nothing,(pl,pu,ql,qu))
                    function port_limits(key)
                        haskey(d,key) || return fill(Inf,n)
                        raw=d[key]
                        values=raw isa Real ? fill(Float64(raw),n) : Float64.(raw)
                        length(values)==n && all(isfinite,values) ? values : fill(Inf,n)
                    end
                    imax=port_limits("i_max");smax=port_limits("s_max")
                    for k in 1:n
                        if options.dispatch_secants
                            diagnostics[:dispatch_secants]+=_add_dispatch_secants!(model,
                                real(lift(v[k],v[k])),real(lift(i[k],i[k])),real(s[k]),imag(s[k]),
                                voltage_range(v[k])./vb,(pl[k],pu[k],ql[k],qu[k])./sb,imax[k]/ib,smax[k]/sb)
                        end
                        options.port_rlt || continue
                        idk="$family/$id/$k"
                        port_bounds,reason=_port_rlt_bounds(voltage_range(v[k]),
                            pl[k],pu[k],ql[k],qu[k];imax=imax[k],smax=smax[k])
                        if port_bounds===nothing
                            push!(diagnostics[:port_rlt_diagnostics],
                                (;id=idk,status=:skipped,reason))
                            continue
                        end
                        _add_port_rlt!(model,lift(v[k],v[k]),lift(i[k],i[k]),
                            s[k],port_bounds,vb,ib)
                        push!(diagnostics[:port_rlt_diagnostics],
                            (;id=idk,status=:applied,reason="",
                             voltage_magnitude=port_bounds.bounds.u,
                             current_magnitude=port_bounds.current_magnitude,
                             power_magnitude=port_bounds.power_magnitude,
                             angle=port_bounds.bounds.angle))
                    end
                end
            end
            priced = copy(d)
            if haskey(d,"energy_cost_rate")
                haskey(d,"cost") && d["cost"]!=d["energy_cost_rate"] && _sdp_refuse("$family/$id conflicting cost aliases")
                priced["cost"]=d["energy_cost_rate"]
            end
            if family==:voltage_source && haskey(priced,"cost") && length(priced["cost"])==Base.count(x -> !isempty(x),v) && length(priced["cost"])!=n
                expanded=zeros(n); cursor=1
                for k in eachindex(v)
                    isempty(v[k]) && continue
                    expanded[k]=priced["cost"][cursor];cursor+=1
                end
                priced["cost"]=expanded
            end
            cost=values_for(priced,"cost",n;default=zeros(n))
            for k in 1:n
                coefficient=options.objective==:cost ? cost[k]*sb/1000 :
                    options.objective==:source_import && family==:voltage_source ? sb : 0.0
                JuMP.add_to_expression!(objective,coefficient*real(s[k]))
            end
        end
    end
    if _soc!==nothing && _soc.physical
        for (family,id,_,_,d) in devices
            family==:line_from && get(d,"passive",false) || continue
            @constraint(model,sum(real,powers[(:line_from,id)])+sum(real,powers[(:line_to,id)])>=0)
        end
    end
    for (v,i,d) in limits
        n=length(v);imax=values_for(d,"i_max",n);smax=values_for(d,"s_max",n)
        for k in 1:n
            if imax!==nothing
                imax[k]>=0 || _sdp_refuse("negative current limit")
                iszero(imax[k]) || @constraint(model,real(lift(i[k],i[k])) <= (imax[k]/ib)^2)
            end
            if smax!==nothing
                smax[k]>=0 || _sdp_refuse("negative apparent-power limit")
                s=lift(v[k],i[k]);@constraint(model,[smax[k]/sb,real(s),imag(s)] in SecondOrderCone())
            end
        end
    end
    for (i,imax,_) in derived
        iszero(imax) && continue # already removed through the electrical basis
        @constraint(model,real(lift(i,i)) <= (imax/ib)^2)
    end
    objective_scale=options.scale_objective ? max(maximum(abs,values(objective.terms);init=0.0),1e-12) : 1.0
    diagnostics[:objective_scale]=objective_scale
    @objective(model,Min,objective/objective_scale)
    omitted=sort!(["ibr/$id/$(d["control_profile"])" for (id,d) in get(net,"ibr",Dict()) if haskey(d,"control_profile")])
    envelopes=sort!([id for (id,d) in get(net,"load",Dict()) if _sdp_has_load_envelope(d)])
    build=SDPBuild(model,H,N,voltage,powers,net,options,vb,anchor,source_v[anchor_k],omitted,envelopes,LNCDiagnostic[],objective_scale,diagnostics)
    for spec in options.voltage_lncs;add_voltage_lnc!(build,spec);end
    if options.lnc==:lines
        fixed=Dict(k=>value*vb for (k,value) in fixed_source_coordinates)
        _add_line_lncs!(build,lnc_lines,terminal_rows,fixed;
            voltage_range=(_,row)->voltage_range(row))
    end
    diagnostics[:removed_affine_constraints]=options.preprocess ? _sdp_preprocess_affine!(model) : 0
    if optimizer isa _SDPDefaultOptimizer
        optimizer_profile=diagnostics[:decomposition]!=:chordal ? :dense :
            get(diagnostics,:consistency,:shared)==:local ? :chordal : :chordal_shared
        JuMP.set_optimizer(model,default_sdp_optimizer(optimizer_profile))
        diagnostics[:optimizer_profile]=Symbol(:clarabel_,optimizer_profile)
    else
        diagnostics[:optimizer_profile]=:caller_supplied
    end
    build
end

struct SDPResult <: AbstractSolveResult
    objective::Float64
    solver_objective_bound::Float64
    moment::Matrix{ComplexF64}
    voltage_candidate::Dict{Tuple{String,String},ComplexF64}
    current_candidate::Dict{Tuple{Symbol,String},Vector{ComplexF64}}
    relaxed_powers::Dict{Tuple{Symbol,String},Vector{ComplexF64}}
    rank_ratio::Float64
    solve::SolveStatus
    omitted_controls::Vector{String}
    load_envelopes::Vector{String}
    lnc_diagnostics::Vector{LNCDiagnostic}
    numerical_diagnostics::Dict{Symbol,Any}
end
solve_status(r::SDPResult)=r.solve
solve_diagnostics(r::SDPResult)=(model_kind=:relaxation, rank_ratio=r.rank_ratio,
    omitted_controls=r.omitted_controls, load_envelopes=r.load_envelopes,
    lnc_diagnostics=r.lnc_diagnostics, numerical=r.numerical_diagnostics,
    physical_feasibility_certified=false, bound_certified=false)

"""Solve IVRSDP. The recovered voltage candidate is not an AC certificate.

`solver_objective_bound` is reported as numerical solver evidence only; it is
not residual-corrected. A feasible AC upper bound is required before reporting
an OPF optimality gap. See the `SDPBuild` method for the safe bound
(`safe_bound`, `repair_*` keywords).
"""
function solve_sdp_opf(input, optimizer=default_sdp_optimizer(); options=SDPOptions(),solver_options=(),
        safe_bound::Union{Bool,Symbol}=true,repair_optimizer=nothing,repair_solver_options=(),repair_threshold=0.0)
    build=build_sdp_opf(input,optimizer;options)
    solve_sdp_opf(build;solver_options,safe_bound,repair_optimizer,repair_solver_options,repair_threshold)
end

"""
    solve_sdp_opf(build::SDPBuild; solver_options=(), safe_bound=true,
                  repair_optimizer=nothing, repair_solver_options=(), repair_threshold=0.0)

Solve an already-built SDP without rebuilding its constraints or cuts.

With `safe_bound=true` (default), `numerical_diagnostics[:safe_bound]` holds the
lower bound (W) of [`multiplier_bound`](@ref) for any solver status with duals:
the PSD multipliers are rebuilt from the linear ones and their cone violation is
charged against the block diagonals, using the entry box
`model.ext[:oa_entry_box]` (see `numerical_diagnostics[:safe_bound_box]`). It
costs one eigendecomposition per clique and uses ordinary double precision.

`safe_bound=:rounded` uses `oa_model_safe_bound` instead: solver multipliers
projected onto their cones and evaluated with a-priori rounding error bounds.
`repair_optimizer` (an LP solver) then repairs the linear multipliers when the
bound trails the dual objective by more than `repair_threshold`; passing one
selects this method. It is weaker or much slower on large feeders.

Evidence level of both: the box comes from network magnitude rows, and the
mapping from network data to those rows is not verified. A failing bound never
fails the solve: it is `nothing` and `numerical_diagnostics[:safe_bound_error]`
holds the message. `safe_bound=false` skips it.
"""
function _sdp_safe_bound(build,method;repair...)
    JuMP.objective_sense(build.model)==JuMP.MOI.MIN_SENSE || return nothing
    if method==:rounded
        s=oa_model_safe_bound(build.model;scale=build.objective_scale,repair...)
    else
        JuMP.has_duals(build.model) || return (bound=-Inf,finite=false,unboxed=-1,residual=NaN,charge=NaN,unmatched=0,method)
        P=SafeBoundProblem(build);s=multiplier_bound(P,SafeMultipliers(P,build.model))
    end
    s===nothing ? nothing : (;s...,method)
end
function solve_sdp_opf(build::SDPBuild;solver_options=(),safe_bound::Union{Bool,Symbol}=true,repair_optimizer=nothing,repair_solver_options=(),repair_threshold=0.0)
    haskey(build.model.ext,:soc_policy) && throw(ArgumentError("use solve_soc_opf for an SOC build; PSD completion is not valid for indefinite moments"))
    safe_bound in (true,false,:multiplier,:rounded) || throw(ArgumentError("safe_bound must be true, false, :multiplier or :rounded"))
    bound_method=safe_bound===true ? (repair_optimizer===nothing ? :multiplier : :rounded) : safe_bound
    options=build.options
    _set_solver_options!(build.model,solver_options)
    export_meta=_result_export_start(build)
    JuMP.optimize!(build.model)
    build.numerical_diagnostics[:result_export]=_result_export_finish!(export_meta,build)
    # Safe lower bound (W) for any solver status with duals: projected conic
    # multipliers over the entry box of the AC lift (oa_model_safe_bound).
    pop!(build.numerical_diagnostics,:safe_bound_error,nothing)
    build.numerical_diagnostics[:safe_bound]=if safe_bound===false
        nothing
    else
        try
            _sdp_safe_bound(build,bound_method;repair_optimizer,repair_solver_options,repair_threshold)
        catch e
            build.numerical_diagnostics[:safe_bound_error]=first(sprint(showerror,e),300)
            nothing
        end
    end
    outcome=_solve_outcome(build.model);status=SolveStatus(outcome)
    if !outcome.optimal
        return SDPResult(NaN,NaN,fill(ComplexF64(NaN),size(build.moment)),
            Dict(k=>ComplexF64(NaN) for k in keys(build.voltage_indices)),
            Dict{Tuple{Symbol,String},Vector{ComplexF64}}(),
            Dict(k=>fill(ComplexF64(NaN),length(v)) for (k,v) in build.powers),NaN,status,build.omitted_controls,build.load_envelopes,copy(build.lnc_diagnostics),copy(build.numerical_diagnostics))
    end
    H=Matrix{ComplexF64}(JuMP.value.(build.moment));eig=eigen(Hermitian(H))
    # Recover from the voltage Gram: free auxiliary current completions must
    # not select the voltage candidate through the largest eigenvalue of H.
    rows=[i for i in values(build.voltage_indices) if i!=0]
    sort!(rows)
    NV=build.nullspace[rows,:]
    veig=eigen(Hermitian(NV*H*NV'))
    build.numerical_diagnostics[:voltage_rank_ratio]=length(veig.values)>1 ? max(0,veig.values[end-1])/max(eps(),veig.values[end]) : 0.0
    if options.recovery==:anchor
        # Conditional mean relative to the prescribed source phasor preserves
        # homogeneous electrical equations and the reference, even when free
        # floating-current/voltage modes dominate the Gram's eigenvectors.
        z=build.nullspace*H*conj.(build.nullspace[build.anchor,:])/conj(build.anchor_voltage/build.voltage_base)
        v=Dict(k=>(i==0 ? 0.0im : build.voltage_base*z[i]) for (k,i) in build.voltage_indices)
    else
        vv=sqrt(max(0,last(veig.values)))*veig.vectors[:,end]
        z=zeros(ComplexF64,size(build.nullspace,1));z[rows]=vv
        phase=iszero(z[build.anchor]) ? 1.0+0im : cis(angle(build.anchor_voltage)-angle(z[build.anchor]))
        v=Dict(k=>(i==0 ? 0.0im : build.voltage_base*z[i]*phase) for (k,i) in build.voltage_indices)
    end
    build.numerical_diagnostics[:recovery]=options.recovery
    ratio=length(eig.values)>1 ? max(0,eig.values[end-1])/max(eps(),eig.values[end]) : 0.0
    bound=try JuMP.objective_bound(build.model) catch; NaN end
    if !isfinite(bound)
        bound=try JuMP.dual_objective_value(build.model) catch; NaN end
    end
    bound*=build.objective_scale
    powers=Dict(k=>ComplexF64.(JuMP.value.(s)).*options.s_base for (k,s) in build.powers)
    SDPResult(JuMP.objective_value(build.model)*build.objective_scale,bound,H,v,_candidate_state(build).currents,powers,ratio,status,build.omitted_controls,build.load_envelopes,copy(build.lnc_diagnostics),copy(build.numerical_diagnostics))
end

"""Inspect declared/derived physical magnitude bounds and missing capability data."""
bound_report(b::SDPBuild)=b.numerical_diagnostics[:bound_report]
