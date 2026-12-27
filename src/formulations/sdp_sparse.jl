# A chordal partial Gram matrix. Every electrical equation's support is covered
# by a clique and eliminated locally. PSD completion then implies A*W=0 globally.
struct SDPSparseMoment
    dimension::Int
    cliques::Vector{Vector{Int}}
    grams::Vector{Any}
    parents::Vector{Int}
    entries::Dict{Tuple{Int,Int},Any}
end

# Lazy local congruence G = (T*H)*Tᴴ. Optimization only needs products declared
# by the support graph and separator constraints; materializing every affine
# entry can dominate construction even though numerical recovery eventually
# needs the full local Gram.
struct SDPLocalGram
    T::Matrix{ComplexF64}
    TH::Matrix{Any}
end
Base.size(G::SDPLocalGram)=(size(G.T,1),size(G.T,1))
Base.size(G::SDPLocalGram,k::Int)=k<=2 ? size(G.T,1) : 1
# Accumulate in place: summing affine expressions term by term copies the
# partial sum each time, which dominated the build of large feeders.
function _sdp_combination(coefficients,expressions)
    out=JuMP.GenericAffExpr{ComplexF64,JuMP.VariableRef}(0.0im)
    for (c,e) in zip(coefficients,expressions)
        iszero(c) || JuMP.add_to_expression!(out,c,e)
    end
    out
end
_sdp_left_product(T,H)=Any[_sdp_combination(view(T,i,:),view(H,:,b)) for i in axes(T,1),b in axes(T,2)]
Base.getindex(G::SDPLocalGram,i::Int,j::Int)=
    _sdp_combination((conj(x) for x in view(G.T,j,:)),view(G.TH,i,:))
function Base.Broadcast.broadcasted(::typeof(JuMP.value),G::SDPLocalGram)
    values=Matrix{ComplexF64}(undef,size(G.TH))
    for i in eachindex(values)
        values[i]=ComplexF64(JuMP.value(G.TH[i]))
    end
    values*G.T'
end
Base.size(H::SDPSparseMoment)=(H.dimension,H.dimension)
Base.size(H::SDPSparseMoment,k::Int)=k<=2 ? H.dimension : 1
function Base.getindex(H::SDPSparseMoment,i::Int,j::Int)
    haskey(H.entries,(i,j)) || throw(ArgumentError("voltage product is outside the SDP clique cover; declare its VoltageLNC in SDPOptions before building"))
    H.entries[(i,j)]
end

function _sdp_sorted_subset(a, b)
    ia = ib = 1
    while ia <= length(a) && ib <= length(b)
        if a[ia] == b[ib]
            ia += 1
            ib += 1
        elseif b[ib] < a[ia]
            ib += 1
        else
            return false
        end
    end
    ia > length(a)
end

# `bound` (magnitudes of the block's coordinates, or nothing) records the safe
# bound's entry box (`_sdp_record_block_box!`); a missing bound is counted.
function _sdp_psd(model,m,cone;bound=nothing)
    if haskey(model.ext,:soc_policy)
        H=@variable(model,[1:m,1:m] in HermitianMatrixSpace())
        _soc_block!(model,H)
        return H
    end
    m==0 && return zeros(ComplexF64,0,0)
    if m==1
        x=@variable(model,lower_bound=0)
        H1=reshape([x+0im],1,1);_sdp_record_block_box!(model,H1,bound)
        return H1
    elseif m==2
        a=@variable(model);b=@variable(model);c=@variable(model);d=@variable(model)
        @constraint(model,[a,b,sqrt(2)*c,sqrt(2)*d] in RotatedSecondOrderCone())
        H2=[a+0im c+im*d;c-im*d b+0im];_sdp_record_block_box!(model,H2,bound)
        return H2
    elseif cone==:hermitian
        Hh=@variable(model,[1:m,1:m] in HermitianPSDCone())
        _sdp_record_block_box!(model,Hh,bound)
        return Hh
    end
    X=@variable(model,[1:2m,1:2m],PSD)
    haskey(model.ext,:ac_audit) && push!(model.ext[:ac_audit].real_embeddings,X)
    _sdp_record_block_box!(model,X,bound)
    [(X[i,j]+X[m+i,m+j]+im*(X[m+i,j]-X[i,m+j]))/2 for i in 1:m,j in 1:m]
end

# Sparse QR orders columns for sparsity only. It can then divide by the tiny
# charging admittances of short lines, section after section: on earthed
# four-wire MV/LV networks entries of N reached 1e26 and A*N was far from zero.
# Clique ranks computed from such an N are too small, so the PSD blocks cut off
# physical states and the model is no longer a relaxation. Sparse LU of
# transpose(A) picks the dependent coordinates by partial pivoting instead.
function _sdp_qr_basis(A)
    F=qr(sparse(A));r=rank(F);n=size(A,2);m=n-r
    R=F.R
    coefficients=UpperTriangular(Matrix{ComplexF64}(R[1:r,1:r])) \ Matrix{ComplexF64}(-R[1:r,r+1:n])
    N=zeros(ComplexF64,n,m)
    N[F.pcol,:]=[coefficients;Matrix{ComplexF64}(I,m,m)]
    N
end

function _sdp_lu_basis(A)
    S=sparse(ComplexF64.(A));n=size(S,2)
    T=qr(sparse(transpose(S)));r=rank(T)
    r==size(S,1) || (S=S[sort(T.pcol[1:r]),:]) # independent equations
    control=SparseArrays.UMFPACK.get_umfpack_control(ComplexF64,Int)
    control[17]=0  # UMFPACK_SCALE: none, rows of transpose(S) are the coordinates
    control[4]=1    # UMFPACK_PIVOT_TOLERANCE: partial pivoting
    control[12]=0  # UMFPACK_SINGLETONS: off, they are pivoted without a size check
    p=lu(sparse(transpose(S));control).p
    dependent=p[1:r];free=p[r+1:n]
    G=lu(S[:,dependent]);N=zeros(ComplexF64,n,n-r)
    N[free,:]=Matrix{ComplexF64}(I,n-r,n-r)
    N[dependent,:]=-(G\Matrix(S[:,free]))
    N[dependent,:].-=G\Matrix(S*N)
    N
end

# Entries are 1 on low-voltage feeders, where QR is kept.
const _SDP_BASIS_GROWTH_LIMIT=10.0
const _SDP_BASIS_RESIDUAL_LIMIT=1e-8
# The rows of A have unit norm. A basis that misses the circuit equations does
# not give a relaxation, so its bounds would certify nothing: refuse it.
function _sdp_sparse_basis(A,diagnostics)
    N=_sdp_qr_basis(A);growth=maximum(abs,N;init=0.0);method=:qr
    if !(growth<=_SDP_BASIS_GROWTH_LIMIT)
        N=_sdp_lu_basis(A);growth=maximum(abs,N;init=0.0);method=:lu
    end
    residual=maximum(abs,A*N;init=0.0)
    if diagnostics!==nothing
        diagnostics[:sparse_basis_method]=method
        diagnostics[:sparse_basis_growth]=growth
        diagnostics[:sparse_basis_residual]=residual
    end
    residual<=_SDP_BASIS_RESIDUAL_LIMIT || _sdp_refuse(
        "sparse basis misses the circuit equations by $residual; try basis=:physical")
    N
end

function _sdp_basis(A,kind;diagnostics=nothing)
    if kind in (:sparse,:auto)
        kind==:auto && size(A,2)-rank(qr(sparse(A)))<=32 && return _sdp_basis(A,:physical_sparse;diagnostics)
        return _sdp_sparse_basis(A,diagnostics)
    end
    N=nullspace(A)
    if kind in (:physical,:physical_sparse) && size(N,2)>0
        pivots=qr(Matrix{ComplexF64}(N'),ColumnNorm()).p[1:size(N,2)]
        N=N/N[pivots,:]
        N[pivots,:]=Matrix{ComplexF64}(I,length(pivots),length(pivots))
        kind==:physical_sparse && return _sdp_physical_sparse(A,pivots,N,diagnostics)
    end
    N
end

# With free physical coordinates fixed, disconnected components of the dependent
# column incidence graph cannot respond to free coordinates outside their rows.
# Solve only structurally present RHS columns. No magnitude threshold removes data.
function _sdp_physical_sparse(A,free,reference,diagnostics)
    n=size(A,2);m=length(free);dependent=setdiff(1:n,free)
    N=zeros(ComplexF64,n,m);N[free,:]=Matrix{ComplexF64}(I,m,m)
    B=sparse(A[:,dependent]);C=sparse(A[:,free])
    rowcols=[Int[] for _ in axes(A,1)]
    for j in axes(B,2), k in nzrange(B,j)
        iszero(nonzeros(B)[k]) || push!(rowcols[rowvals(B)[k]],j)
    end
    parent=collect(eachindex(dependent))
    function root(i)
        while parent[i]!=i
            parent[i]=parent[parent[i]];i=parent[i]
        end
        i
    end
    for js in rowcols
        isempty(js) && continue
        for j in js;parent[root(j)]=root(first(js));end
    end
    groups=Dict{Int,Vector{Int}}()
    for j in eachindex(dependent);push!(get!(groups,root(j),Int[]),j);end
    components=sort!(collect(values(groups));by=first)
    solved_columns=0
    for js in components
        rows=findall(r->!isempty(rowcols[r]) && root(first(rowcols[r]))==root(first(js)),axes(A,1))
        # A dependent component with no forcing is exactly zero in every basis column.
        rhs=findall(j->any(!iszero,C[rows,j]),1:m)
        isempty(rhs) && continue
        F=qr(B[rows,js])
        if rank(F)!=length(js)
            if diagnostics!==nothing
                diagnostics[:basis_structural_components]=length(components)
                diagnostics[:basis_fallback]=true
                diagnostics[:basis_fallback_reason]=:dependent_rank
            end
            return reference
        end
        N[dependent[js],rhs]=F \ Matrix(-C[rows,rhs])
        solved_columns+=length(rhs)
    end
    difference=norm(N-reference,Inf)/max(1.,norm(reference,Inf))
    residual=norm(A*N,Inf)/max(1.,norm(A,Inf)*norm(N,Inf))
    # Retain the original representation when floating-point solves disagree.
    fallback=!isfinite(difference) || !isfinite(residual) || difference>1e-8 || residual>1e-10
    if diagnostics!==nothing
        diagnostics[:basis_structural_components]=length(components)
        diagnostics[:basis_rhs_columns]=solved_columns
        diagnostics[:basis_map_difference]=difference
        diagnostics[:basis_relative_residual]=residual
        diagnostics[:basis_fallback]=fallback
        diagnostics[:basis_fallback_reason]=fallback ? :map_residual : :none
    end
    fallback ? reference : N
end

function _sdp_cliques(n,supports; ordering=:minimum_degree, diagnostics=nothing)
    ordering in (:minimum_degree,:minimum_fill) ||
        throw(ArgumentError("unknown chordal ordering"))
    graph=[Set{Int}() for _ in 1:n]
    for support in supports, i in support,j in support
        i==j || push!(graph[i],j)
    end
    original_edges=sum(length,graph) ÷ 2
    active=trues(n);bags=Vector{Int}[]
    fill_edges=0
    for _ in 1:n
        candidates=findall(active)
        function score(k)
            degree=length(graph[k])
            ordering==:minimum_degree && return (degree,degree,k)
            neighbors=collect(graph[k]);missing=0
            for a in eachindex(neighbors),b in a+1:length(neighbors)
                neighbors[b] in graph[neighbors[a]] || (missing+=1)
            end
            (missing,degree,k)
        end
        i=argmin(score,candidates)
        neighbors=sort!(collect(graph[i]));push!(bags,sort!([i;neighbors]))
        for a in eachindex(neighbors),b in a+1:length(neighbors)
            j,k=neighbors[a],neighbors[b]
            if !(k in graph[j])
                push!(graph[j],k);push!(graph[k],j);fill_edges+=1
            end
        end
        for j in neighbors;delete!(graph[j],i);end
        active[i]=false;empty!(graph[i])
    end
    # Retain maximal cliques, deterministically.
    # Compare the already sorted vectors directly. Materializing variable-length
    # tuples here gives the compiler a pathological `Tuple{Int,Vararg{Int}}`
    # ordering problem on large sparse feeders.
    function bag_order(i, j)
        a, b = bags[i], bags[j]
        length(a) == length(b) || return length(a) > length(b)
        for k in eachindex(a)
            a[k] == b[k] || return a[k] < b[k]
        end
        i < j
    end
    order=sortperm(eachindex(bags);lt=bag_order)
    maximal=Vector{Int}[]
    containing=[Int[] for _ in 1:n]
    for k in order
        bag=bags[k]
        pivot=argmin(i -> length(containing[i]),bag)
        any(j -> _sdp_sorted_subset(bag,maximal[j]),containing[pivot]) && continue
        push!(maximal,bag)
        index=length(maximal)
        for i in bag
            push!(containing[i],index)
        end
    end
    # Maximum-weight clique tree has the running-intersection property.
    # Prim's algorithm only updates cliques that share a vertex with the newly
    # selected clique. An inverted vertex-to-clique index avoids constructing
    # every pairwise intersection, which is prohibitive for wide feeders.
    memberships=[Int[] for _ in 1:n]
    for (k,clique) in enumerate(maximal), i in clique
        push!(memberships[i],k)
    end
    selected=[1];parents=[0];chosen=falses(length(maximal));chosen[1]=true
    best_weights=zeros(Int,length(maximal));best_parents=ones(Int,length(maximal))
    counts=zeros(Int,length(maximal));touched=Int[];overlap_updates=0
    function update_weights!(clique,position)
        empty!(touched)
        for i in clique, k in memberships[i]
            chosen[k] && continue
            iszero(counts[k]) && push!(touched,k)
            counts[k]+=1
        end
        for k in touched
            if counts[k]>best_weights[k]
                best_weights[k]=counts[k]
                best_parents[k]=position
            end
            counts[k]=0
        end
        overlap_updates+=length(touched)
    end
    update_weights!(maximal[1],1)
    for _ in 2:length(maximal)
        best_weight=-1;best=0
        for k in eachindex(maximal)
            if !chosen[k] && best_weights[k]>best_weight
                best_weight=best_weights[k];best=k
            end
        end
        push!(selected,best);push!(parents,best_parents[best]);chosen[best]=true
        update_weights!(maximal[best],length(selected))
    end
    out=maximal[selected]
    if diagnostics!==nothing
        diagnostics[:chordal_ordering]=ordering
        diagnostics[:aggregate_sparsity_edges]=original_edges
        diagnostics[:chordal_fill_edges]=fill_edges
        diagnostics[:unmerged_maximal_cliques]=length(out)
        diagnostics[:unmerged_max_clique_order]=maximum(length,out;init=0)
        diagnostics[:clique_tree_overlap_updates]=overlap_updates
    end
    out,parents
end

# PSD-completion representation for a partial Hermitian matrix. The aggregate
# support graph is chordally extended, each maximal-clique principal submatrix
# is PSD, and a clique tree supplies only the independent separator equalities.
function _sdp_chordal_psd(model,n,supports,cone;
                          ordering=:minimum_degree,clique_size=32,
                          diagnostics=Dict{Symbol,Any}())
    cliques,parents=_sdp_cliques(n,supports;ordering,diagnostics)
    diagnostics[:unmerged_cliques]=length(cliques)
    cliques,parents=_sdp_merge_cliques(cliques,parents,clique_size)
    grams=Any[];entries=Dict{Tuple{Int,Int},Any}()
    separator_orders=Int[]
    for (index,clique) in enumerate(cliques)
        G=_sdp_psd(model,length(clique),cone);push!(grams,G)
        if parents[index]!=0
            parent=cliques[parents[index]]
            shared=intersect(clique,parent);push!(separator_orders,length(shared))
            for (a,i) in enumerate(clique),j in clique[a:end]
                j in shared && i in shared || continue
                b=findfirst(==(j),clique)
                reference=entries[(i,j)]
                @constraint(model,real(G[a,b])==real(reference))
                i==j || @constraint(model,imag(G[a,b])==imag(reference))
            end
        end
        for (a,i) in enumerate(clique),(b,j) in enumerate(clique)
            get!(entries,(i,j),G[a,b])
        end
    end
    diagnostics[:cliques]=length(cliques)
    diagnostics[:clique_orders]=length.(cliques)
    diagnostics[:separator_ranks]=separator_orders
    diagnostics[:separator_real_dimension]=sum(abs2,separator_orders;init=0)
    SDPSparseMoment(n,cliques,grams,parents,entries)
end

# Size of the union of two sorted, duplicate-free vectors.
function _sdp_union_size(a::Vector{Int},b::Vector{Int})
    i=j=1;n=0
    while i<=length(a) && j<=length(b)
        if a[i]==b[j];i+=1;j+=1 elseif a[i]<b[j];i+=1 else j+=1 end
        n+=1
    end
    n+(length(a)-i+1)+(length(b)-j+1)
end

# Minimal binary min-heap on tuples (no external dependency).
function _sdp_heap_push!(h,x)
    push!(h,x);k=length(h)
    while k>1
        p=k÷2;h[p]<=h[k] && break
        h[p],h[k]=h[k],h[p];k=p
    end
end
function _sdp_heap_pop!(h)
    top=h[1];last=pop!(h)
    if !isempty(h)
        h[1]=last;k=1;n=length(h)
        while true
            l=2k;r=l+1;m=k
            l<=n && h[l]<h[m] && (m=l);r<=n && h[r]<h[m] && (m=r)
            m==k && break
            h[m],h[k]=h[k],h[m];k=m
        end
    end
    top
end

function _sdp_merge_by_size!(bags,neighbors,active,limit)
    for i in eachindex(bags);bags[i]=sort!(unique(bags[i]));end
    ver=zeros(Int,length(bags));heap=NTuple{5,Int}[]
    add!(i,j)=begin
        a,b=minmax(i,j);sz=_sdp_union_size(bags[a],bags[b])
        sz<=limit && _sdp_heap_push!(heap,(sz,a,b,ver[a],ver[b]))
    end
    for i in eachindex(bags),j in neighbors[i];i<j && add!(i,j);end
    while !isempty(heap)
        _,i,j,vi,vj=_sdp_heap_pop!(heap)
        (active[i] && active[j] && ver[i]==vi && ver[j]==vj && j in neighbors[i]) || continue
        bags[i]=sort!(union(bags[i],bags[j]));ver[i]+=1
        for k in neighbors[j]
            delete!(neighbors[k],j)
            if k!=i;push!(neighbors[k],i);push!(neighbors[i],k);end
        end
        delete!(neighbors[i],j);empty!(neighbors[j]);active[j]=false
        for k in neighbors[i];add!(i,k);end
    end
end

# Amalgamate adjacent tree bags. This adds fill products, preserves running
# intersection and PSD-completion equivalence, and avoids hundreds of tiny cones.
function _sdp_merge_cliques(cliques,parents,limit;N=nothing,weight=1.0)
    bags=copy(cliques);neighbors=[Set{Int}() for _ in bags];active=trues(length(bags))
    ranks=Dict{Tuple,Int}()
    reduced(c)=get!(ranks,Tuple(sort(c))) do
        C=N[c,:];s=svdvals(C)
        count(>(maximum(size(C))*eps(Float64)*maximum(s;init=0.0)),s)
    end
    # Surrogate for cone algebra plus separator coupling, NOT a prediction of
    # KKT factorization time. A complex separator of rank s has s^2 real rows.
    cone_cost(r)=Float64(r)^3+8.0
    overlap_cost(c)=weight*Float64(reduced(c))^3
    for (i,p) in enumerate(parents)
        p==0 && continue
        push!(neighbors[i],p);push!(neighbors[p],i)
    end
    if N===nothing
        # Size policy: always merge the adjacent pair with the smallest union
        # (≤ limit). A priority queue with lazily invalidated entries makes this
        # O(E log E) instead of rescanning every edge per merge (quadratic; 67%
        # of the build time on 1500+ bus feeders). Ties break by (size, i, j).
        _sdp_merge_by_size!(bags,neighbors,active,limit)
    end
    while N!==nothing
        best=(0.0,0,0)
        for i in findall(active),j in neighbors[i]
            i<j || continue
            merged=union(bags[i],bags[j])
            begin
                r=reduced(merged);r<=limit || continue
                score=cone_cost(r)-cone_cost(reduced(bags[i]))-cone_cost(reduced(bags[j]))-
                    overlap_cost(intersect(bags[i],bags[j]))
                # Adjacent amalgamation leaves other separator ranks unchanged
                # by running intersection. Only this edge disappears.
            end
            score<best[1] && (best=(score,i,j))
        end
        best[2]==0 && break
        _,i,j=best;bags[i]=sort!(union(bags[i],bags[j]))
        for k in neighbors[j]
            delete!(neighbors[k],j)
            if k!=i;push!(neighbors[k],i);push!(neighbors[i],k);end
        end
        delete!(neighbors[i],j);empty!(neighbors[j]);active[j]=false
    end
    order=[first(findall(active))];outparents=[0];visited=Set(order)
    for i in order
        for j in sort!(collect(neighbors[i]))
            j in visited && continue
            push!(visited,j);push!(order,j);push!(outparents,findfirst(==(i),order))
        end
    end
    bags[order],outparents
end

# Independent coordinates of a clique (rows of C = N[clique,:], numerical rank r
# relative to the scale of the whole clique). `:pivoted` is column-pivoted QR
# over all rows. The two preference policies first take preferred rows
# (voltages or currents) whose QR pivots are significant at the scale of the
# whole clique, then complete the set with the other rows, pivoting on what the
# chosen rows do not already span. A preference selection is kept only if the
# chosen rows reproduce every row of the clique to relative residual
# `_SDP_CLIQUE_SELECTION_TOL`; otherwise the pivoted selection is used.
# Returns (selected row positions, used_fallback, relative residual).
const _SDP_CLIQUE_SELECTION_TOL=1e-10
function _sdp_selection_residual(C,rows)
    isempty(rows) && return norm(C)==0 ? 0.0 : 1.0
    norm(C-(C/C[rows,:])*C[rows,:])/max(norm(C),floatmin())
end
function _sdp_clique_selection(C,r,policy,is_voltage)
    pick(M,k)=k==0 ? Int[] : qr(Matrix{ComplexF64}(M'),ColumnNorm()).p[1:k]
    pivoted=pick(C,r)
    policy==:pivoted && return pivoted,false,_sdp_selection_residual(C,pivoted)
    smax=maximum(svdvals(C);init=0.0);tol=maximum(size(C))*eps(Float64)*smax
    first=findall(policy==:voltages_first ? is_voltage : .!is_voltage)
    chosen=Int[]
    if !isempty(first)
        F=qr(Matrix{ComplexF64}(C[first,:]'),ColumnNorm())
        d=abs.(diag(F.R));r1=min(r,count(>(tol),d))
        chosen=first[F.p[1:r1]]
    end
    if length(chosen)<r
        Q=isempty(chosen) ? zeros(ComplexF64,size(C,2),0) : Matrix(qr(Matrix{ComplexF64}(C[chosen,:]')).Q)[:,1:length(chosen)]
        others=setdiff(axes(C,1),chosen)
        R=C[others,:]-(C[others,:]*Q)*Q'
        chosen=vcat(chosen,others[pick(R,r-length(chosen))])
    end
    res=_sdp_selection_residual(C,chosen)
    res<=_SDP_CLIQUE_SELECTION_TOL && return chosen,false,res
    pivoted,true,_sdp_selection_residual(C,pivoted)
end

function _sdp_sparse_moment(model,A,supports,options,diagnostics;scales=ones(size(A,2)),voltage_coordinates=Set{Int}())
    N=_sdp_scaled_basis(A,options.basis,scales;diagnostics);m=size(N,2)
    diagnostics[:basis]=options.basis==:auto ? (m<=32 ? :physical_sparse : :sparse) : options.basis
    n=size(A,2)
    if options.decomposition==:auto && m<=32
        diagnostics[:decomposition]=:dense
        diagnostics[:electrical_residual]=norm(A*N,Inf);diagnostics[:reduced_dimension]=m
        return _sdp_psd(model,m,options.cone;bound=_sdp_reduced_bound(model,N)),N
    end
    diagnostics[:decomposition]=:chordal
    cliques,parents=_sdp_cliques(n,supports;
        ordering=options.chordal_ordering,diagnostics)
    diagnostics[:unmerged_cliques]=length(cliques)
    diagnostics[:clique_merge]=options.clique_merge
    cliques,parents=_sdp_merge_cliques(cliques,parents,options.clique_size;
        N=options.clique_merge==:cost ? N : nothing,weight=options.clique_overlap_weight)
    selections=Vector{Int}[];fallbacks=0;selection_residual=0.0
    for clique in cliques
        C=N[clique,:];singular=svdvals(C)
        r=count(>(maximum(size(C))*eps(Float64)*maximum(singular;init=0.0)),singular)
        sel,fell_back,res=_sdp_clique_selection(C,r,options.clique_coordinates,[i in voltage_coordinates for i in clique])
        push!(selections,clique[sel]);fallbacks+=fell_back;selection_residual=max(selection_residual,res)
    end
    diagnostics[:clique_coordinates]=options.clique_coordinates
    diagnostics[:clique_selection_fallbacks]=fallbacks
    diagnostics[:clique_selection_residual]=selection_residual
    diagnostics[:clique_voltage_fraction]=sum(count(in(voltage_coordinates),s) for s in selections;init=0)/max(1,sum(length,selections;init=0))
    separator_ranks=Int[]
    for (k,p) in enumerate(parents)
        p==0 && continue
        C=N[intersect(cliques[k],cliques[p]),:];s=svdvals(C)
        push!(separator_ranks,count(>(maximum(size(C))*eps(Float64)*maximum(s;init=0.0)),s))
    end
    diagnostics[:separator_ranks]=separator_ranks
    diagnostics[:separator_real_dimension]=sum(abs2,separator_ranks;init=0)
    diagnostics[:clique_cost_proxy]=sum(r->Float64(r)^3+8.0,length.(selections);init=0.0)+
        options.clique_overlap_weight*sum(r->Float64(r)^3,separator_ranks;init=0.0)
    if any(length(c)==m for c in selections)
        diagnostics[:decomposition]=:dense
        diagnostics[:electrical_residual]=norm(A*N,Inf)
        diagnostics[:reduced_dimension]=m
        return _sdp_psd(model,m,options.cone;bound=_sdp_reduced_bound(model,N)),N
    end
    consistency=options.consistency==:auto ? (m<=32 ? :shared : :local) : options.consistency
    diagnostics[:consistency]=consistency
    if consistency==:substituted && !haskey(model.ext,:soc_policy)
        return _sdp_substituted_cliques(model,A,N,cliques,parents,selections,
            supports,options,diagnostics),Matrix{ComplexF64}(I,n,n)
    elseif consistency in (:local,:substituted)
        return _sdp_local_cliques(model,A,N,cliques,parents,selections,
            supports,options,diagnostics),Matrix{ComplexF64}(I,n,n)
    end
    # One shared reduced Hermitian matrix gives overlap consistency by
    # construction. Only clique restrictions must be PSD. PSD completion gives
    # an equivalent global feasible moment, possibly with different free entries.
    H=@variable(model,[1:m,1:m] in HermitianMatrixSpace())
    _sdp_record_block_box!(model,H,_sdp_reduced_bound(model,N))
    function entry(i,j)
        out=JuMP.GenericAffExpr{ComplexF64,JuMP.VariableRef}(0im)
        for a in 1:m,b in 1:m
            c=N[i,a]*conj(N[j,b])
            iszero(c) || JuMP.add_to_expression!(out,c,H[a,b])
        end
        out
    end
    entries=Dict{Tuple{Int,Int},Any}();grams=Any[]
    for (clique,selected) in zip(cliques,selections)
        for i in clique,j in clique
            get!(entries,(i,j)) do;entry(i,j);end
        end
        push!(grams,[entries[(i,j)] for i in clique,j in clique])
        r=length(selected)
        C=[entries[(i,j)] for i in selected,j in selected]
        if haskey(model.ext,:soc_policy)
            _soc_block!(model,C)
        elseif r==1
            @constraint(model,real(C[1,1])>=0)
        elseif r==2
            @constraint(model,[real(C[1,1]),real(C[2,2]),sqrt(2)*real(C[1,2]),sqrt(2)*imag(C[1,2])] in RotatedSecondOrderCone())
        elseif r>2
            @constraint(model,Symmetric([real.(C) -imag.(C);imag.(C) real.(C)]) in PSDCone())
        end
    end
    diagnostics[:clique_orders]=length.(selections);diagnostics[:cliques]=length(cliques)
    diagnostics[:electrical_residual]=norm(A*N,Inf)
    diagnostics[:reduced_dimension]=m
    SDPSparseMoment(n,cliques,grams,parents,entries),Matrix{ComplexF64}(I,n,n)
end

# Bounds on the reduced coordinates y of z = N y from the coordinate magnitudes
# |z| ≤ m (safe-bound entry box only; returns nothing when no box is recorded).
#
# Derivation (exact arithmetic on the floating-point matrices P and N; P need
# not be the exact pseudo-inverse, any matrix is valid). Assume z = N y exactly
# (range membership of AC-feasible states: not verified, see sdp_numerics.jl)
# and |z| ≤ m. With R = I − P N: P z = y − R y, so y = P z + R y and
# componentwise |y| ≤ |P| m + |R| |y|. Taking ∞-norms, with ρ ≥ ‖|R|‖∞ < 1,
# ‖y‖∞ ≤ ‖|P| m‖∞ + ρ‖y‖∞, hence ‖y‖∞ ≤ T := ‖|P| m‖∞/(1 − ρ), and then
# |y_a| ≤ (|P| m)_a + (Σ_b |R_ab|)·T. The computed R̂ = fl(I − fl(P N)) satisfies
# |R| ≤ (1 + 2u)|R̂| + γ_{n+4}|P||N| (complex inner products of length n).
# Every quantity is rounded upward with the a-priori model of sdp_numerics.jl.
# A box is refused when ρ ≥ 0.5 (P far from a left inverse) or |P| m is not finite.
function _sdp_reduced_bound(model,N)
    mz=get(model.ext,:sdp_magnitudes,nothing);mz===nothing && return nothing
    n,r=size(N);r==0 && return Float64[]
    P=pinv(N);aP=abs.(P)
    pm=zeros(r)
    for a in 1:r
        t=0.0
        for k in 1:n;c=aP[a,k];c>0 && (t+=c*mz[k]);end    # exact zeros skipped: no 0·∞
        pm[a]=_sdp_up(t,n+3)
        isfinite(pm[a]) || return nothing
    end
    S=_sdp_up.(aP*abs.(N),n+5)                  # ≥ |P||N| (two hypots, a product, n−1 sums)
    Rh=Matrix{ComplexF64}(I,r,r)-P*N
    Rub=_sdp_up.(abs.(Rh).+_sdp_γ(n+4).*S,8)    # ≥ |R| entrywise
    rs=[_sdp_up(sum(view(Rub,a,:)),r) for a in 1:r]
    ρ=maximum(rs)
    (isfinite(ρ) && ρ<0.5) || return nothing
    T=_sdp_up(maximum(pm)/(1-ρ),3)
    [_sdp_up(pm[a]+rs[a]*T,2) for a in 1:r]
end

function _sdp_local_cliques(model,A,N,cliques,parents,selections,supports,
                            options,diagnostics)
    grams=Any[];entries=Dict{Tuple{Int,Int},Any}();projection_residual=0.0;coefficient=0.0
    required=Dict{Int,Set{Int}}()
    require!(i,j)=push!(get!(required,i,Set{Int}()),j)
    for support in supports,i in support,j in support
        require!(i,j)
    end
    separator_coordinates=[Int[] for _ in cliques]
    for index in eachindex(cliques)
        parents[index]==0 && continue
        shared=intersect(cliques[index],cliques[parents[index]])
        if !isempty(shared)
            C=N[shared,:];singular=svdvals(C)
            rank=count(>(maximum(size(C))*eps(Float64)*maximum(singular;init=0.0)),singular)
            shared=shared[qr(Matrix{ComplexF64}(C'),ColumnNorm()).p[1:rank]]
        end
        separator_coordinates[index]=shared
        for i in shared,j in shared
            require!(i,j)
        end
    end
    for (index,(clique,selected)) in enumerate(zip(cliques,selections))
        r=length(selected)
        T=r==0 ? zeros(ComplexF64,length(clique),0) : N[clique,:]/N[selected,:]
        for (k,i) in enumerate(selected)
            T[findfirst(==(i),clique),:]=[j==k ? 1.0 : 0.0 for j in 1:r]
        end
        projection_residual=max(projection_residual,norm(N[clique,:]-T*N[selected,:],Inf)/max(norm(N[clique,:],Inf),eps()))
        # A neutral voltage behind a large grounding admittance can be 1e-12
        # of a phase voltage. Normalize local coordinates BEFORE imposing PSD.
        scales=[norm(N[i,:]) for i in selected]
        coefficient=max(coefficient,maximum(abs,T;init=0.0))
        T=T*Diagonal(scales)
        mz=get(model.ext,:sdp_magnitudes,nothing)
        # Local coordinates h with z_i = scales[k]·h_k for the selected i: |h_k| ≤ m_i/scales[k].
        H=_sdp_psd(model,r,options.cone;bound=mz===nothing ? nothing : [_sdp_up(mz[i]/scales[k],1) for (k,i) in enumerate(selected)])
        # Associate the symbolic congruence as (T*H)*Tᴴ. Expanding every
        # G[i,j] independently costs O(|C|²r²); the factored construction is
        # O(|C|r² + |C|²r) and is algebraically identical.
        TH=_sdp_left_product(T,H)
        G=SDPLocalGram(T,TH)
        push!(grams,G)
        if parents[index]!=0
            shared=separator_coordinates[index]
            # Independent separator coordinates suffice: every other separator
            # coordinate is already an electrical linear combination of these.
            for (ki,i) in enumerate(shared),j in shared[ki:end]
                f=(G[findfirst(==(i),clique),findfirst(==(j),clique)]-entries[(i,j)])/(norm(N[i,:])*norm(N[j,:]))
                @constraint(model,real(f)==0)
                i==j || @constraint(model,imag(f)==0)
            end
        end
        position=Dict(value=>i for (i,value) in enumerate(clique))
        for (i,gi) in enumerate(clique),gj in get(required,gi,Set{Int}())
            (haskey(position,gj) && !haskey(entries,(gi,gj))) || continue
            entries[(gi,gj)]=haskey(entries,(gj,gi)) ? conj(entries[(gj,gi)]) : G[i,position[gj]]
        end
    end
    diagnostics[:clique_orders]=length.(selections);diagnostics[:cliques]=length(cliques)
    diagnostics[:clique_basis_residual]=projection_residual
    # Largest coefficient expressing a clique coordinate in its selected ones.
    diagnostics[:clique_map_max]=coefficient
    diagnostics[:electrical_residual]=norm(A*N,Inf);diagnostics[:reduced_dimension]=size(N,2)
    SDPSparseMoment(size(A,2),cliques,grams,parents,entries)
end

# Shared-entry form of `_sdp_local_cliques`: the entries of a child clique on its
# separator ARE the parent's affine expressions, so no linking rows and no
# duplicated variables are needed. Each clique adds true Hermitian variables only
# for the new part of its moment, and imposes the PSD condition on the complete
# clique block. The feasible set of the original entries is unchanged.
#
# Local coordinates must start with the separator, which removes the freedom to
# pivot. Where that makes the clique map large (> `clique_map_limit`) the clique
# keeps pivoted coordinates and explicit linking rows, as in `_sdp_local_cliques`.
#
# In this form each variable is private to one block, so its conic dual has one
# small equality system per variable: see `dual_model` for solvers with matrix
# variables (Mosek).
function _sdp_substituted_cliques(model,A,N,cliques,parents,selections,supports,options,diagnostics)
    grams=Any[];entries=Dict{Tuple{Int,Int},Any}();required=Dict{Int,Set{Int}}()
    require!(i,j)=push!(get!(required,i,Set{Int}()),j)
    for s in supports,i in s,j in s;require!(i,j);end
    rank(C)=(s=svdvals(C);count(>(maximum(size(C))*eps(Float64)*maximum(s;init=0.0)),s))
    pivots(C,r)=qr(Matrix{ComplexF64}(C'),ColumnNorm()).p[1:r]
    separators=[Int[] for _ in cliques]
    for k in eachindex(cliques)
        parents[k]==0 && continue
        shared=intersect(cliques[k],cliques[parents[k]])
        isempty(shared) || (C=N[shared,:];shared=shared[pivots(C,rank(C))])
        separators[k]=shared
        for i in shared,j in shared;require!(i,j);end
    end
    function clique_map(clique,selected)
        T=N[clique,:]/N[selected,:]
        for (k,i) in enumerate(selected);T[findfirst(==(i),clique),:]=[j==k ? 1.0 : 0.0 for j in eachindex(selected)];end
        T
    end
    linked=0;coefficient=0.0;projection=0.0;implied=0;orders=Int[]
    mz=model.ext[:sdp_magnitudes]
    for (index,clique) in enumerate(cliques)
        shared=separators[index];selected=selections[index];r=length(selected);link=Int[]
        if !isempty(shared)
            # Complete the separator to a coordinate set of the clique: pivot on
            # the part of the other rows orthogonal to the separator's row space.
            Q=Matrix(qr(Matrix{ComplexF64}(N[shared,:]')).Q)[:,1:length(shared)]
            other=setdiff(clique,shared);R=N[other,:]-(N[other,:]*Q)*Q'
            candidate=[shared;r>length(shared) ? other[pivots(R,r-length(shared))] : Int[]]
            T=clique_map(clique,candidate)
            if all(isfinite,T) && maximum(abs,T)<=options.clique_map_limit
                selected=candidate
            else
                link=shared;shared=Int[];linked+=1
            end
        end
        T=clique_map(clique,selected);r=length(selected);ns=length(shared)
        projection=max(projection,norm(N[clique,:]-T*N[selected,:],Inf)/max(norm(N[clique,:],Inf),eps()))
        T[abs.(T).<1e-13].=0
        coefficient=max(coefficient,maximum(abs,T;init=0.0));push!(orders,r)
        scales=[norm(N[i,:]) for i in selected]
        H=Matrix{Any}(undef,r,r)
        if ns==0
            H=_sdp_hermitian_variables(model,r)
        else
            fresh=_sdp_hermitian_variables(model,r;skip=ns)
            for a in 1:r,b in a:r
                x=b<=ns ? entries[(selected[a],selected[b])]/(scales[a]*scales[b]) : fresh[a,b]
                H[a,b]=a==b ? real(x)+0im : x
                a==b || (H[b,a]=conj(H[a,b]))
            end
        end
        _sdp_record_block_box!(model,H,[_sdp_up(mz[i]/scales[k],1) for (k,i) in enumerate(selected)])
        # Without new coordinates the block is a principal block of its parent.
        r>ns ? _sdp_require_psd!(model,H) : (implied+=1)
        D=T*Diagonal(scales)
        TH=_sdp_left_product(D,H)
        G=SDPLocalGram(D,TH);push!(grams,G)
        position=Dict(v=>i for (i,v) in enumerate(clique))
        for (ki,i) in enumerate(link),j in link[ki:end]
            f=(G[position[i],position[j]]-entries[(i,j)])/(norm(N[i,:])*norm(N[j,:]))
            @constraint(model,real(f)==0)
            i==j || @constraint(model,imag(f)==0)
        end
        for (i,gi) in enumerate(clique),gj in get(required,gi,Set{Int}())
            (haskey(position,gj) && !haskey(entries,(gi,gj))) || continue
            entries[(gi,gj)]=haskey(entries,(gj,gi)) ? conj(entries[(gj,gi)]) : G[i,position[gj]]
        end
    end
    diagnostics[:linked_cliques]=linked;diagnostics[:implied_cliques]=implied
    diagnostics[:clique_orders]=orders;diagnostics[:cliques]=length(cliques)
    diagnostics[:clique_basis_residual]=projection;diagnostics[:clique_map_max]=coefficient
    diagnostics[:electrical_residual]=norm(A*N,Inf);diagnostics[:reduced_dimension]=size(N,2)
    SDPSparseMoment(size(A,2),cliques,grams,parents,entries)
end

# Hermitian matrix of new variables; entries with both indices ≤ skip stay zero.
function _sdp_hermitian_variables(model,r;skip=0)
    H=zeros(JuMP.GenericAffExpr{ComplexF64,JuMP.VariableRef},r,r)
    for b in skip+1:r,a in 1:b
        x=@variable(model);H[a,b]=x+0im
        a==b && continue
        y=@variable(model);H[a,b]=x+im*y;H[b,a]=conj(H[a,b])
    end
    H
end
function _sdp_require_psd!(model,H)
    r=size(H,1);re(a,b)=JuMP.AffExpr(0.0)+real(H[a,b]);i_(a,b)=a==b ? JuMP.AffExpr(0.0) : JuMP.AffExpr(0.0)+imag(H[a,b])
    r==1 && return @constraint(model,[re(1,1)] in JuMP.MOI.PositiveSemidefiniteConeTriangle(1))
    r==2 && return @constraint(model,[re(1,1),re(2,2),sqrt(2)*re(1,2),sqrt(2)*i_(1,2)] in RotatedSecondOrderCone())
    X=Matrix{JuMP.AffExpr}(undef,2r,2r)                  # upper triangle of [R -J;J R]
    for b in 1:r,a in 1:b
        x=re(a,b);X[a,b]=x;X[r+a,r+b]=x;y=i_(a,b)
        X[a,r+b]=-y;a==b || (X[b,r+a]=y)
    end
    @constraint(model,Symmetric(X,:U) in PSDCone())
end

# The partial matrix is sufficient for optimization. Completion is needed only
# to report a voltage candidate. A pseudoinverse handles singular separators;
# this numerical completion is not an AC or PSD feasibility certificate.
function _sdp_moment_value(H::SDPSparseMoment)
    W=zeros(ComplexF64,size(H));seen=Int[]
    for (clique,gram) in zip(H.cliques,H.grams)
        G=ComplexF64.(JuMP.value.(gram));shared=intersect(clique,seen);fresh=setdiff(clique,seen)
        if !isempty(shared) && !isempty(fresh)
            ri=findall(in(fresh),clique);si=findall(in(shared),clique)
            W[fresh,seen]=G[ri,si]*pinv(Hermitian(W[shared,shared]);rtol=sqrt(eps(Float64)))*W[shared,seen]
            W[seen,fresh]=W[fresh,seen]'
        end
        W[fresh,fresh]=G[findall(in(fresh),clique),findall(in(fresh),clique)]
        # Retain directly constrained entries for each newly introduced variable.
        if !isempty(shared)
            W[fresh,shared]=G[findall(in(fresh),clique),findall(in(shared),clique)]
            W[shared,fresh]=W[fresh,shared]'
        end
        append!(seen,fresh)
    end
    W
end
Base.Broadcast.broadcasted(::typeof(JuMP.value),H::SDPSparseMoment)=_sdp_moment_value(H)
function _lnc_lift(H::SDPSparseMoment,N,a,b)
    out=JuMP.GenericAffExpr{ComplexF64,JuMP.VariableRef}(0.0im)
    for (i,c) in a,(j,d) in b;JuMP.add_to_expression!(out,c*conj(d),H[i,j]);end
    out
end
