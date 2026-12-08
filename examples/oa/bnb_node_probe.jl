# Branch-and-bound node probe for IVROA (finding 27).
#
#   MTHREADS=4 NOFB=1 CUTOFF=1 julia --project=test/integration examples/oa/bnb_node_probe.jl CASE [K]
#
# Builds and solves the root relaxation, rebuilds it from its own bounds, then
# branches on the K voltage boxes with the largest McCormick duals (midpoint of
# the rotated real part) and rebuilds/solves both children. Reports build and
# solve seconds, safe-bound gap (vs the local NLP objective, not verified),
# change from the root bound, and containment of the local NLP optimum in the
# child that contains it. MTHREADS: Mosek threads; NOFB=1: no fallback solve;
# CUTOFF=1: repair only when it decides pruning (the cutoff is the local NLP
# objective from Ipopt with OA_NLP_TOL tolerances, default 1e-10; the probe
# stops if that solve is not optimal).
# CFG picks the configuration (its solver is used). MosekTools is loaded only
# for a /mosek configuration, so Clarabel runs need no Mosek installation, e.g.
# CFG=default+linecone+psd/nominal/drop/rltcomb/clarreg for the default line-PSD setup.
# CASE is a path or a reduced ENWL feeder name in ENWL_DIR (default
# ${BMOPF_DATA}/benchmarks/ENWLbenchmark/reduced).
include(joinpath(@__DIR__,"run_oa_panel.jl"))
const F=FormulationLab
case=ARGS[1];K=parse(Int,get(ARGS,2,"3"))
cfg=get(ENV,"CFG","default+linecone/nominal/drop/rltcomb/mosek")
c=OA_CONFIGS[cfg]
c.solver==:mosek && oa_require_mosek()
path=isfile(case) ? case : joinpath(oa_enwl_dir(),case*".json")
net,sb,_,_=_oa_prepare(path)
ivr=IVRNLPOptions(lifting=:powers,transformer_scaling=:nominal,ground_scaling=:voltage,s_base=sb,objective=:source_import)
scale=F._ivrn_objective_scale(ivr)
ex=build_ivr_nlp_opf(net,Ipopt.Optimizer;options=ivr)
# Tight tolerances, as in run_oa_panel.jl (finding 40): the UB is a pruning cutoff.
rn=F.solve_ivr_nlp_opf(ex;solver_options=_oa_nlp_options())
rn.solve.optimal || error("local NLP solve not optimal ($(rn.solve.termination_status)); no upper bound / cutoff for the probe")
ub=rn.objective
point=oa_point(ex.model)
extra=Dict{Symbol,Any}(pairs(c.extra))
:obbt in c.bounds && (extra[:obbt_solver_options]=_oa_obbt_options(c.solver))
get(extra,:obbt_rank,:width)==:dual && (extra[:obbt_rank_solver_options]=_oa_solver_options(c.solver))
o=OAOptions(;ivr,families=c.families,bounds=c.bounds,extra...)
# child nodes: same structure, no OBBT, propagate the branched box
oc=OAOptions(;ivr,families=c.families,bounds=filter(!=(:obbt),c.bounds),(k=>v for (k,v) in extra if !startswith(string(k),"obbt"))...)
gap(x)=round(100*(ub-x)/abs(ub);digits=4)
function node(B,opts)
    bt=@elapsed b=build_ivr_oa_opf(net,_oa_optimizer(c.solver);options=opts,bounds=B)
    if c.solver==:mosek
        nt=parse(Int,get(ENV,"MTHREADS","1"))
        so=merge(_oa_solver_options(:mosek),(MSK_IPAR_NUM_THREADS=nt,))
        fb=get(ENV,"NOFB","0")=="1" ? nothing : merge(so,(MSK_IPAR_INTPNT_SOLVE_FORM=1,))
    else
        so=_oa_solver_options(c.solver);fb=nothing   # Clarabel: no fallback, no Mosek repair
    end
    st=@elapsed r=solve_ivr_oa_opf(b;solver_options=so,fallback_solver_options=fb,_oa_repair(c.solver)...,repair_cutoff=get(ENV,"CUTOFF","0")=="1" ? ub : nothing)
    sbd=r.diagnostics[:safe_bound]
    dob=r.diagnostics[:dual_objective]
    global LASTINFO="att=$([(a.status[1:min(end,6)],round(a.seconds;digits=1)) for a in r.diagnostics[:attempts]]) rep=$(round(sbd.repair_seconds;digits=1))s gain=$(round(100*(sbd.bound-sbd.solver_bound)/abs(ub);digits=4)) dual=$(dob===nothing ? "—" : round(100*(ub-dob)/abs(ub);digits=4))"
    b,sbd.bound,bt,st,b.diagnostics[:timings]
end
b0,lb0,bt0,st0,tm0=node(nothing,o)
B0=b0.bounds;B0.selection===nothing && (B0.selection=copy(B0.variables))
println(case," root: gap%=",gap(lb0)," build=",round(bt0;digits=1)," solve=",round(st0;digits=1)," ",LASTINFO," timings=",Dict(k=>round(v;digits=1) for (k,v) in tm0))
# repeat root build from the same bounds (rebuild determinism)
_,lb0b,bt0b,st0b,_=node(deepcopy(B0),oc)
println("  rebuild from root bounds: gap%=",gap(lb0b)," build=",round(bt0b;digits=1)," solve=",round(st0b;digits=1))
# rank owners by dual on the solved root model
m=b0.model;w=Dict{String,Float64}()
for (cr,names) in m.ext[:oa_row_owners]
    JuMP.is_valid(m,cr) || continue
    f=JuMP.constraint_object(cr).func;v=abs(JuMP.dual(cr))*maximum(abs,values(f.terms);init=0.0)
    for n in names;endswith(n,"/u") && (w[n]=get(w,n,0.0)+v);end
end
top=first(sort(collect(w);by=last,rev=true),K)
bylabel=Dict(ch.label=>ch for ch in b0.channels)
val(f)=JuMP.value(v->F._oa_fixed(v) ? F._oa_fixval(v) : point[F._oa_key(v)],f)
for (n,_) in top
    label=n[1:end-2];ch=bylabel[label];cb=F._oa_cb(B0,ch)
    re,_=F._oa_rotated_u(ch);x=val(re);lo,hi=cb.u[1],cb.u[2];mid=(lo+hi)/2
    res=String[]
    for (side,(a,z)) in (("lo",(lo,mid)),("hi",(mid,hi)))
        B=deepcopy(B0);cbc=F._oa_cb(B,ch);cbc.u=(a,z,cbc.u[3],cbc.u[4])
        b,lb,bt,st,_=node(B,oc)
        inside=a<=x<=z
        viol=inside ? length(oa_containment_report(b,point;atol=1e-6)) : -1
        push!(res,"$side: gap%=$(gap(lb)) Δlb%=$(round(100*(lb-lb0)/abs(ub);digits=4)) build=$(round(bt;digits=1)) solve=$(round(st;digits=1)) $LASTINFO"*(inside ? " viol=$viol" : ""))
    end
    println("  branch $label re∈[$(round(lo;digits=4)),$(round(hi;digits=4))] x*=$(round(x;digits=4)): ",join(res," | "))
    flush(stdout)
end
