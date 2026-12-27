# Magnitudes |z_k| ≤ m_k of AC-feasible states, for the safe bound's entry box.
#
# `_sdp_magnitude_bounds` (sdp_numerics.jl) propagates one row at a time and needs
# a row with at most one unbounded coordinate. With line charging the current
# limit of a line end contains a series current and several voltages, so on
# four-wire networks it can stall although the limits bound every coordinate.
# `_sdp_limit_inverse` uses all rows at once instead.

# A limit is raised to at least this fraction of its row's coefficient sum (per
# unit). Raising a limit only weakens the result, and a tiny one would amplify
# rounding errors in the state by its inverse.
const _SDP_LIMIT_FLOOR=1e-8
# Singular values below this fraction of the largest count as free directions.
const _SDP_FREE_TOLERANCE=1e-10
const _SDP_LIMIT_INVERSE_MAX=2000    # largest null-space dimension (dense SVD)

"""
Bounds from all magnitude rows together: `(; status, bounds, directions)`.

Let the columns of N span the solutions of the equations (rows with M = 0), let C
hold the limit rows |C z| ≤ M and D = diag(1/M). For a state z = N y and any
matrix P, with R = I − P D C N,

    y = P (D C z) + R y,   |D C z| ≤ 1,

so ‖y‖∞ ≤ T := ‖|P|1‖∞/(1 − ‖R‖∞) and |z| ≤ |N P| 1 + |N| |R| 1 T. P is a computed
pseudo-inverse, and any error in it is part of R. Rounding is bounded as in
sdp_numerics.jl. As for the other entry boxes, z = N y is assumed for the
floating-point N.

`status` is `:bounded`; `:free` if some direction is seen by no equation and no
limit, in which case no finite bound exists and `directions` lists the
coordinates of each; or `:refused` (‖R‖∞ ≥ 1/2, no accurate basis, or too large).
The rank decision selects the status only: it never makes a bound valid.
"""
function _sdp_limit_inverse(n,rows,fixed)
    refused=(status=:refused,bounds=nothing,directions=Vector{Int}[])
    function matrix(selected)
        I_=Int[];J=Int[];V=ComplexF64[]
        for (r,row) in enumerate(selected),(k,c) in row;push!(I_,r);push!(J,k);push!(V,c);end
        sparse(I_,J,V,length(selected),n)
    end
    equations=[(s=norm(collect(values(row)));Dict(k=>c/s for (k,c) in row)) for (row,M) in rows if iszero(M) && any(!iszero,values(row))]
    limits=Any[(row,M) for (row,M) in rows if !iszero(M) && isfinite(M)]
    append!(limits,((_sdp_e(k),_sdp_up(abs(v),2)) for (k,v) in fixed))
    N=try
        _sdp_sparse_basis(matrix(equations),nothing)
    catch e
        e isa SDPInapplicableError || rethrow()
        return refused
    end
    r=size(N,2)
    r==0 && return (status=:bounded,bounds=zeros(n),directions=Vector{Int}[])
    r<=_SDP_LIMIT_INVERSE_MAX || return refused
    weights=[1/max(M,_SDP_LIMIT_FLOOR*sum(abs,values(row))) for (row,M) in limits]
    # Zero rows make the SVD return all r right singular vectors.
    m=max(length(limits),r);append!(weights,zeros(m-length(limits)))
    C=matrix([[row for (row,_) in limits];[_SDPRow() for _ in length(limits)+1:m]])
    B=weights.*(C*N)
    # Powers of two: exact.
    column=[(s=maximum(abs,view(B,:,a));iszero(s) ? 1.0 : exp2(-round(log2(s)))) for a in 1:r]
    N=N.*column';B=B.*column'
    all(isfinite,B) || return refused
    F=svd(B)
    free=findall(<=(_SDP_FREE_TOLERANCE*F.S[1]),F.S)
    isempty(free) || return (status=:free,bounds=nothing,directions=_sdp_free_directions(N*F.V[:,free]))
    P=F.V*(F.U'./F.S);aP=abs.(P);aN=abs.(N)
    K=n+m+r+16;γ=_sdp_γ(K)
    G=weights.*(abs.(C)*aN)                         # |B − D C N| ≤ γ G and |B| ≤ (1 + γ) G
    residual=_sdp_up.(abs.(Matrix{ComplexF64}(I,r,r)-P*B).+4γ.*(aP*G).+eps(),K)
    rs=[_sdp_up(sum(view(residual,a,:)),K) for a in 1:r]
    ones_=[_sdp_up(sum(view(aP,a,:)),K) for a in 1:r]
    ρ=maximum(rs)
    isfinite(ρ) && ρ<0.5 || return refused
    T=_sdp_up(maximum(ones_)/(1-ρ),4)
    bounds=zeros(n)
    for block in Iterators.partition(1:n,256)       # N*P is n × m: never stored whole
        W=abs.(N[block,:]*P)
        for (j,k) in enumerate(block)
            tail=sum(aN[k,a]*(2γ*ones_[a]+rs[a]*T) for a in 1:r)
            bounds[k]=_sdp_up(_sdp_up(sum(view(W,j,:)),K)+_sdp_up(tail,K),2)
        end
    end
    (status=:bounded,bounds=bounds,directions=Vector{Int}[])
end

# Coordinates moved by each free direction. Pivoting on coordinates separates
# directions that act on different parts of the network.
function _sdp_free_directions(D)
    q=size(D,2);pivots=qr(Matrix{ComplexF64}(D'),ColumnNorm()).p[1:q]
    X=D/D[pivots,:]
    [findall(>(1e-6*maximum(abs,view(X,:,a))),abs.(view(X,:,a))) for a in 1:q]
end

"""
Magnitudes of all state coordinates: propagation, and if that leaves any
unbounded, propagation again from the bounds of `_sdp_limit_inverse`. Returns
`(; magnitudes, method, directions)` with method `:propagation`,
`:limit_inverse`, `:free` or `:refused`; the last two leave infinite entries.
"""
function _sdp_state_magnitudes(n,rows,fixed)
    # The value of a row of fixed phasors only is their computed sum. A cancelled
    # sum (the zero sequence of a balanced source) is pure rounding error, about
    # 1e-16, and bounds nothing. Such rows are implied by the fixed phasors.
    kept=[(row,M) for (row,M) in rows if iszero(M) || !all(k->haskey(fixed,k),keys(row))]
    m=_sdp_magnitude_bounds(n,kept,fixed)
    all(isfinite,m) && return (magnitudes=m,method=:propagation,directions=Vector{Int}[])
    f=_sdp_limit_inverse(n,kept,fixed)
    f.status==:bounded || return (magnitudes=m,method=f.status,directions=f.directions)
    seeds=Any[(_sdp_e(k),max(f.bounds[k],floatmin())) for k in 1:n]
    (magnitudes=_sdp_magnitude_bounds(n,Any[seeds;kept],fixed),method=:limit_inverse,directions=Vector{Int}[])
end

# One sentence per free direction, naming what it moves and a limit that would
# bound it. `voltage` maps (bus, terminal) to coordinates.
function _sdp_missing_limits(directions,voltage,devices)
    terminal=Dict(k=>key for (key,k) in voltage if k!=0)
    current=Dict{Int,String}()
    for (family,id,_,i,_) in devices, (h,row) in enumerate(i)
        length(row)==1 && get!(current,only(keys(row)),"$family/$id/$h")
    end
    list(names)=(u=sort!(unique(names));join(first(u,3),", ")*(length(u)>3 ? " and $(length(u)-3) more" : ""))
    map(directions) do d
        buses=[terminal[k][1] for k in d if haskey(terminal,k)]
        currents=[current[k] for k in d if haskey(current,k)]
        parts=String[]
        isempty(buses) || push!(parts,"the voltages at bus "*list(buses)*" (a limit to ground on one of them, v_max or vn_max, may be missing)")
        isempty(currents) || push!(parts,"the currents "*list(currents)*" (a current limit i_max, or a voltage floor vpn_min or vpp_min on a load or generator, may be missing)")
        isempty(parts) && push!(parts,"$(length(d)) internal currents")
        "no equation or limit bounds "*join(parts," and ")
    end
end
