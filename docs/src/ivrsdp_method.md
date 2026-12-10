# Tech note: lower bounds from the current–voltage semidefinite relaxation

This note is for readers who want to know how far a local solution of a
multiconductor optimal power flow (OPF) problem can be from the global
optimum, and how much trust a computed lower bound deserves. It assumes
either a background in optimization or one in power systems, not both: the
[terms](@ref ivrsdp-terms) each group may be missing are defined below. After
reading it you can state what `IVRSDP` computes, say when it equals the
relaxations in the literature, and read the gap it reports.

`IVRSDP` writes the OPF in rectangular currents and voltages and eliminates
Ohm's and Kirchhoff's laws, which are linear in these variables. It replaces
the remaining products by the entries of a positive semidefinite matrix and
solves the resulting semidefinite program (SDP). A post-processing step then
turns the solver's approximate multipliers into a *safe bound*: a number that
stays below the optimum of the nonconvex problem for any termination status
of the solver, with floating-point error accounted for.

![Five steps lead from network data to a safe bound; a local solve supplies the upper bound, and the two give the gap.](assets/ivrsdp_pipeline.svg)

*Figure 1. The method and the sections that describe each step.*

The relaxation is the classical first-order one. For a network whose currents
are all determined by its voltages, it has the same optimal value as the
bus-injection SDP of the literature (Proposition 2). This package adds the
choice of coordinates, the device and neutral models that this choice allows,
and the safe bound. No statement on this page is a verified proof about a
network: the safe bound has unverified steps, listed in Section 7.

The companion note of BMOPFTools.jl,
[*Global lower bounds from local-solver multipliers*](https://frederikgeth.github.io/BMOPFTools.jl/dev/global_bound_method/),
bounds the same problem from the multipliers of one local solve. We reuse its
worked example and call it the multiplier note.

## [Terms and notation](@id ivrsdp-terms)

All electrical quantities are in per unit (pu): voltages are divided by the
source voltage magnitude, powers by `s_base`, and currents by their quotient.

| Term | Meaning here |
|:--|:--|
| Relaxation | A problem with a larger feasible set and the same objective. Its minimum is a lower bound on the original minimum. |
| Multiplier | The dual variable of a constraint: the weight with which the constraint enters the Lagrangian. |
| Positive semidefinite | A Hermitian matrix ``X`` with ``v^HXv\ge0`` for every vector ``v``, written ``X\succeq0``. |
| Rank one | A matrix of the form ``xx^H``. |
| Null space of ``A`` | The vectors ``z`` with ``Az=0``. |
| Wye, delta | A device connected between phases and a common point (wye) or between pairs of phases (delta). A coil is one such two-terminal element. |
| Neutral, Kron reduction | The neutral is the return conductor of a four-wire network. Kron reduction removes it from the equations by assuming its voltage is zero at every bus. |
| ZIP load | A load whose power is a sum of constant-impedance, constant-current and constant-power parts. |
| DER | Distributed energy resource, here rooftop generation. |

| Symbol | Meaning |
|:--|:--|
| ``z`` | state: all complex voltages and currents |
| ``A`` | matrix of the linear circuit laws, ``Az=0`` |
| ``N``, ``y`` | a basis of the null space of ``A`` and the reduced state, ``z=Ny`` |
| ``H`` | the matrix that stands for ``yy^H`` |
| ``M`` | the matrix that stands for ``zz^H``; ``M=NHN^H`` |
| ``W`` | the matrix that stands for ``UU^H``, with ``U`` the voltages |
| ``f^\star``, ``LB``, ``UB`` | global optimum, a lower bound, an upper bound |
| ``x^H`` | conjugate transpose of ``x`` |

## 1. The question

The multiconductor OPF is a nonconvex program, and a status of
`LOCALLY_SOLVED` reports approximate first-order conditions at one point. A
statement about global optimality needs two numbers,

```math
LB \;\le\; f^\star \;\le\; UB ,
```

where ``f^\star`` is the global optimum, ``UB`` is the objective of a feasible
point and ``LB`` is a value that no feasible point can beat. The local solve
supplies a candidate for ``UB``. This note is about ``LB``.

A *relaxation* supplies a lower bound by enlarging the feasible set to a convex
one, over which the minimum can be computed. Its quality is measured by the
gap ``(UB-LB)/|UB|``. The multiplier note obtains ``LB`` from the local
solver's multipliers at the cost of a few factorizations. That bound closes the
gap when the Lagrangian has no negative curvature along the circuit laws and is
too loose to use otherwise. The SDP costs a conic solve and does not depend on
the local solution. On the feeders of Section 9 it is the bound that remains
useful in the cases where the multiplier bound fails.

## 2. From a quadratic program to a semidefinite program

Write the OPF as a quadratically constrained quadratic program (QCQP): minimize
a quadratic cost subject to bounds ``\ell_k`` and ``u_k`` on ``m`` quadratic
functions of a complex vector ``x\in\mathbb{C}^n``,

```math
f^\star=\min_x\; x^H C x
\quad\text{s.t.}\quad \ell_k \le x^H Q_k x \le u_k,\quad k=1,\dots,m,
```

with Hermitian matrices ``C`` and ``Q_k``. Every function is a homogeneous
quadratic form; Section 4 explains why the OPF has this shape. Powers, squared
magnitudes and losses are of this kind: the complex power ``u\,\bar\imath`` of
a voltage ``u`` and a current ``i`` has real and imaginary parts that are
Hermitian forms in ``(u,i)``.

A quadratic form is linear in the outer product of its argument. With
``\langle Q,X\rangle=\operatorname{tr}(QX)`` the inner product of two Hermitian
matrices,

```math
x^H Q x=\operatorname{tr}(Q\,xx^H)=\langle Q, X\rangle,\qquad X=xx^H .
```

A matrix has the form ``xx^H`` if and only if it is positive semidefinite
and has rank at most one. Substituting ``X`` therefore moves all the
nonconvexity of the problem into a single condition,

```math
f^\star=\min_X\; \langle C,X\rangle
\quad\text{s.t.}\quad \ell_k\le\langle Q_k,X\rangle\le u_k,\quad
X\succeq0,\quad \operatorname{rank}X\le1 .
```

**Lemma 1 (Shor relaxation).** Let ``f^{sdp}`` be the optimal value of the
problem above without the rank condition. Then ``f^{sdp}\le f^\star``.

*Proof.* If ``x`` is feasible for the QCQP, then ``X=xx^H`` is feasible for the
relaxed problem and has the same objective. The relaxed problem minimizes over
a set that contains all such ``X``. ∎

The relaxed problem is an SDP: a linear objective over the intersection of an
affine set with the cone of positive semidefinite matrices. It is convex, and
interior-point methods solve it to a given accuracy in polynomial time. The
construction goes back to Shor (ref. 1); Lavaei and Low brought it to OPF
(ref. 2), and Low's tutorial (ref. 3) and the survey of Molzahn and Hiskens
(ref. 4) place it among the other relaxations.

### The dual view

The dual of the SDP attaches a multiplier ``y_k`` to each
quadratic row and requires the matrix ``C-\sum_k y_kQ_k`` to be positive
semidefinite. That matrix is the Hessian of the Lagrangian of the QCQP. The
SDP therefore searches for the multipliers that make the Lagrangian convex and
its minimum largest, and under a constraint qualification its value is the
best bound that any Lagrangian of the QCQP can give. This is the link to the
multiplier note: that note evaluates the Lagrangian bound at the multipliers
of one local solution, and its Proposition 1 shows that the value of the
relaxation is the ceiling of such bounds. The SDP reaches that ceiling by
optimizing the multipliers; it cannot exceed it.

### Exactness

If the relaxed problem has a solution of rank
one, its factor ``x`` is feasible and optimal for the QCQP and the relaxation
is called *exact*. Exactness is a property of an instance. Sufficient
conditions exist for restricted classes of networks (Section 10); none covers
the networks treated here, so we measure the gap and do not assume it is zero.

## 3. Eliminate the circuit laws, then lift

### Linear laws in the lifted space

In rectangular currents and voltages, Ohm's law and Kirchhoff's current law
are linear. Collect all voltages and currents in a state vector ``z`` and the
linear laws as ``Az=0`` (Section 4 shows they are homogeneous). The QCQP is

```math
\min_z\; z^HCz\quad\text{s.t.}\quad Az=0,\quad
\ell_k\le z^HQ_kz\le u_k .
```

A linear row cannot be written in terms of ``M=zz^H`` alone, but its products
with the state can. Multiplying row ``a^Tz=0`` by the conjugate of each
coordinate ``\bar z_j`` gives ``a^TM e_j=0``, in total ``AM=0``. These are the
products of the reformulation-linearization technique of Sherali and Adams
(ref. 5), taken for every linear equality and every variable. The lifted set
with all of them imposed has a simple description.

**Proposition 1 (eliminate, then lift).** Let the columns of ``N`` form a
basis of the null space of ``A``. Then

```math
\{M\succeq0:\ AM=0\}=\{NHN^H:\ H\succeq0\}.
```

*Proof.* If ``M=NHN^H`` with ``H\succeq0``, then ``M\succeq0`` and
``AM=ANHN^H=0``. Conversely, let ``M\succeq0`` with ``AM=0``. Every column of
``M`` lies in the null space of ``A``, which is the range of ``N``. Let
``N^+`` be a left inverse of ``N``. Then ``NN^+M=M``, and since ``M`` is
Hermitian also ``M(N^+)^HN^H=M``. Hence ``M=N\,H\,N^H`` with
``H=N^+M(N^+)^H\succeq0``. ∎

`IVRSDP` uses the right-hand side. It writes ``z=Ny``, lifts the reduced
state ``y`` to ``H`` in place of ``yy^H``, and evaluates every product of two
physical quantities ``a^Tz`` and ``b^Tz`` as the linear expression
``(a^TN)\,H\,(b^TN)^H``. Proposition 1 gives this three consequences.

- The circuit laws hold for every matrix in the relaxed set, in the strong
  sense ``AM=0``, and not only for a rank-one point recovered afterwards.
- No product of a circuit law with a variable can be added as a cut, because
  all of them already hold.
- The matrix ``H`` has the dimension of the null space of ``A``, which is
  smaller than the number of voltages and currents.

### The choice of basis and the bus-injection relaxation

The null space has many bases. They all give the same bound.

**Proposition 2 (basis independence).** Let ``N`` and ``N'=NT`` be two bases
of the null space of ``A``, with ``T`` invertible. The relaxations built on
``N`` and on ``N'`` have the same optimal value, and their feasible sets
correspond through ``H=TH'T^H``.

*Proof.* ``NHN^H=N'H'N'^H`` when ``H=TH'T^H``, and ``H\succeq0`` if and only
if ``H'\succeq0`` because ``T`` is invertible. Every constraint and the
objective depend on ``H`` only through ``NHN^H``. ∎

**Corollary (bus-injection form).** Suppose the voltages parametrize the null
space: the map from ``y`` to the voltage part ``U`` of ``z`` is invertible.
Choose the basis in which ``y=U``. Then ``H`` stands for ``W=UU^H``, every
current is ``I=YU`` for an admittance matrix ``Y`` read from ``N``, and the
relaxation is the bus-injection SDP in the voltage matrix ``W`` with the same
constraints. By Proposition 2 every other basis gives the same value.

The assumption of the corollary holds when each current is fixed by the
voltages through the linear laws. That is the case for lines (Ohm's law), for
constant-impedance devices, and for a device whose terminal currents are the
only unknown currents at its terminals, since Kirchhoff's law then determines
them. It fails in three situations that are common in distribution networks:

- two dispatchable devices share a terminal, so that only the sum of their
  currents is determined;
- a device is delta-connected, so that its coil currents are determined by its
  terminal currents only up to a circulating component;
- a terminal is perfectly grounded, so that its ground current is free.

In these cases the reduced state contains current coordinates next to the
voltages, and ``H`` is a joint matrix of voltages and those currents. The
voltage matrix ``W`` is a principal submatrix of it. So is the matrix of delta
voltages and currents that Zhao, Dall'Anese and Low introduce as a separate
semidefinite block (ref. 12). A principal submatrix of a positive semidefinite
matrix is positive semidefinite, so with the same constraints the joint matrix
is at least as tight as the separate blocks. We have not measured how much
tighter it is.

For a network of wye devices with one device per bus, the corollary shows
that `IVRSDP` is the bus-injection SDP of the literature in other coordinates,
with the same value. The coordinates decide which devices can be modeled
(Section 4) and how the solver behaves (Section 8).

### A worked example: one line, one load

We take the example of the multiplier note. A source of voltage ``E=1`` pu
feeds a constant-power load ``p`` through a line of resistance ``r``, with one
phase and real quantities. The receiving voltage is ``V`` and the current is
``I``:

```math
\min\; EI\quad\text{s.t.}\quad V+rI-E=0,\quad VI=p,\quad
0\le V\le1.1,\quad 0\le I\le4 ,
```

with ``r=1/4`` and ``p=3/4``. The objective is the power drawn from the
source. Substituting Ohm's law into the load equation gives ``I^2-4I+3=0``.
The feasible set consists of the high-voltage solution ``(V,I)=(3/4,1)`` and
the low-voltage solution ``(1/4,3)``, and the global optimum is 1.

The state is ``z=(E,V,I)`` and Ohm's law is the single row of ``A``. The null
space has dimension two. Take ``y=(E,I)`` as reduced state, so that
``V=E-rI``, and lift

```math
H=\begin{bmatrix}h_{EE}&h_{EI}\\h_{EI}&h_{II}\end{bmatrix}\succeq0,
\qquad h_{EE}=1 .
```

The entry ``h_{EI}`` stands for ``EI`` and ``h_{II}`` for ``I^2``. The fixed
source magnitude is the row ``h_{EE}=1``; no constant has to be appended to
the state. The load equation ``VI=(E-rI)I=p`` becomes the linear row
``h_{EI}-r\,h_{II}=p``, and the objective is ``h_{EI}``. With ``h_{EE}=1``,
positive semidefiniteness is the single inequality ``h_{II}\ge h_{EI}^2``,
which replaces the equality ``h_{II}=h_{EI}^2`` of the rank-one case.

Eliminating ``h_{II}`` between the load row and this inequality gives
``r\,h_{EI}^2-h_{EI}+p\le0``, that is ``1\le h_{EI}\le3``. The relaxed set
projects onto the segment between the two solutions, and its minimum is 1,
attained at ``H=\begin{bmatrix}1&1\\1&1\end{bmatrix}``, which has rank one.
The relaxation is exact on this example and returns the high-voltage solution
without a starting point. Maximizing over the same set gives 3, the
low-voltage solution, so the relaxed set is the convex hull of the two
solutions in these coordinates (Figure 2).

![The rank-one matrices form a parabola, the load row is a line, and the relaxed set is the segment of the line between its two crossings with the parabola.](assets/ivrsdp_example_set.svg)

*Figure 2. The worked example in the lifted coordinates. The feasible set of
the original problem is the two crossings. Dropping the rank condition adds
the segment between them, and the objective is smallest at its left end.*

Because a ``2\times2`` semidefinite constraint with a unit corner is a convex
quadratic inequality, the example can be solved with the nonlinear solver
this documentation already uses:

```@example ivrsdp_method
using JuMP, Ipopt

r, p = 0.25, 0.75

function ivr_relaxation()
    m = Model(Ipopt.Optimizer)
    set_silent(m)
    set_attribute(m, "tol", 1e-12)
    @variable(m, 0 <= h_EI <= 4, start = 2)     # stands for E*I
    @variable(m, 0 <= h_II <= 16, start = 5)    # stands for I^2
    load = @constraint(m, h_EI - r * h_II == p) # V*I = p with V = E - r*I
    @constraint(m, 0 <= 1 - r * h_EI <= 1.1)    # 0 <= E*V <= 1.1
    @constraint(m, h_II >= h_EI^2)              # H is positive semidefinite
    @objective(m, Min, h_EI)
    optimize!(m)
    return (bound = objective_value(m), h_II = value(h_II), nu = dual(load))
end

ivr = ivr_relaxation()
(bound = round(ivr.bound; digits = 6), h_II = round(ivr.h_II; digits = 6),
 nu = round(ivr.nu; digits = 6))
```

The multiplier of the load row is 2. This is the multiplier that the
multiplier note finds at the high-voltage solution, where its reduced
curvature test passes. A local solver started near the low-voltage solution
returns the multiplier ``-2``, which gives the bound ``-1.5``; the SDP finds
the certifying multiplier itself.

Proposition 2 can be checked on the same example. With the voltages
``(E,V)`` as reduced state, ``I=(E-V)/r``, the matrix is
``W=\begin{bmatrix}1&w\\w&w_{VV}\end{bmatrix}``, the load row is
``(w-w_{VV})/r=p`` and the objective is ``(1-w)/r``. This is the
bus-injection relaxation. The change of basis is ``(E,I)^T=T\,(E,V)^T`` with
``T=\begin{bmatrix}1&0\\1/r&-1/r\end{bmatrix}``.

```@example ivrsdp_method
function bim_relaxation()
    m = Model(Ipopt.Optimizer)
    set_silent(m)
    set_attribute(m, "tol", 1e-12)
    @variable(m, 0 <= w <= 1.1, start = 0.5)      # stands for E*V
    @variable(m, 0 <= w_VV <= 1.21, start = 0.5)  # stands for V^2
    @constraint(m, (w - w_VV) / r == p)
    @constraint(m, w_VV >= w^2)
    @objective(m, Min, (1 - w) / r)
    optimize!(m)
    return (bound = objective_value(m), W = [1 value(w); value(w) value(w_VV)])
end

bim = bim_relaxation()
T = [1 0; 1/r -1/r]
@assert isapprox(bim.bound, ivr.bound; atol = 1e-6)
@assert isapprox(T * bim.W * T', [1 ivr.bound; ivr.bound ivr.h_II]; atol = 1e-5)
(bim_bound = round(bim.bound; digits = 6), TWT = round.(T * bim.W * T'; digits = 5))
```

Both relaxations return 1, and the congruence ``TWT^H`` reproduces the matrix
``H`` of the current–voltage form.

### A case with a gap

The relaxation is not always exact, and one change to the example shows it.
Cap the receiving voltage at ``V\le0.5``. The cap is not a realistic limit; it
is chosen to exclude the high-voltage solution, so that the only feasible
point is the low-voltage one and the optimum is 3. The package imposes a
magnitude limit on the squared magnitude, here ``V^2\le0.25``, which in the
lifted variables is the linear row
``h_{VV}=1-2r\,h_{EI}+r^2h_{II}\le0.25``. With the load row this gives
``h_{EI}\ge2.25``: the relaxed set is the part of the segment of Figure 2 to
the right of 2.25, and the bound is 2.25 against an optimum of 3.

A valid row can narrow the gap. Both ``V\ge0`` and ``0.5E-V\ge0`` hold, so
their product ``0.5\,EV-V^2\ge0`` holds as well, and it is linear in the
lifted variables. Adding it raises the bound to 2.5. This is the mechanism of
the strengthening rows of Section 4.

```@example ivrsdp_method
function capped_relaxation(; product_row)
    m = Model(Ipopt.Optimizer)
    set_silent(m)
    set_attribute(m, "tol", 1e-12)
    @variable(m, 0 <= h_EI <= 4, start = 2.5)
    @variable(m, 0 <= h_II <= 16, start = 7)
    @constraint(m, h_EI - r * h_II == p)
    @constraint(m, h_II >= h_EI^2)
    h_EV = 1 - r * h_EI                       # stands for E*V
    h_VV = 1 - 2r * h_EI + r^2 * h_II         # stands for V^2
    @constraint(m, h_VV <= 0.25)              # V^2 <= 0.5^2
    product_row && @constraint(m, 0.5 * h_EV - h_VV >= 0)   # V*(0.5E - V) >= 0
    @objective(m, Min, h_EI)
    optimize!(m)
    return objective_value(m)
end

plain, strengthened = capped_relaxation(product_row = false), capped_relaxation(product_row = true)
@assert isapprox(plain, 2.25; atol = 1e-6) && isapprox(strengthened, 2.5; atol = 1e-6)
(optimum = 3.0, plain = round(plain; digits = 6), strengthened = round(strengthened; digits = 6))
```

The gaps are 25 % and 17 %. Both bounds are valid; each is the best that its
set of rows can prove.

## 4. The multiconductor model

This section states which parts of a distribution network enter ``A``, which
enter as rows on ``H``, and which need a further relaxation. The
[formulation page](sdp.md) gives the equations component by component.

### State and linear laws

The vector ``z`` holds the complex voltage of every bus terminal, neutrals
included, and the complex current of every line end, device coil, transformer
winding, switch and grounding branch. Neutral conductors are kept as
terminals; no Kron reduction is applied.

The matrix ``A`` holds the line voltage drops with full series impedance
matrices, the shunt-current laws, Kirchhoff's current law at every terminal
that is not perfectly grounded, the maps between coil and terminal quantities
of wye and delta devices, constant-impedance device laws, and the equations
of fixed-tap transformers. Perfectly grounded voltages are removed as zeros.

A source prescribes voltage phasors. The ratios between prescribed phasors
are linear homogeneous equations and enter ``A``. One squared magnitude is
fixed by a single row on ``H``, as ``h_{EE}=1`` in the example. All laws and
limits are then homogeneous of degree one or two, which is why the lift needs
no constant coordinate.

### Rows on the lifted matrix

With ``M=NHN^H``, a product of two physical quantities is a linear expression
in ``H``. The table lists the constraints of the model by how they enter.

| Constraint | In the original variables | In the lifted variables |
|:--|:--|:--|
| Coil power: constant-power loads, dispatch boxes, linear costs | bilinear, ``u\,\bar\imath`` | linear |
| Voltage magnitude, upper limit (any pair of terminals) | convex quadratic | linear |
| Voltage magnitude, lower limit | nonconvex quadratic | linear |
| Current magnitude limit, including the shunt current of a line end | convex quadratic | linear |
| Apparent-power limit | nonconvex | second-order cone on entries of ``H`` |
| Constant-current, ZIP and exponential loads | not quadratic | power-cone envelope |

The last row is a further relaxation. Loads that are not quadratic are
enclosed by power-cone envelopes (ref. 19), which relax the load law in
addition to dropping the rank condition. A result lists the loads concerned,
and the size of this additional relaxation has not been quantified.

### Strengthening

Two families of valid rows are added to the plain relaxation. Current
magnitude bounds implied by power and voltage limits are imposed on the
diagonal of the current block (`current_bounds`). Where a device's power box
excludes the origin and its voltage is bounded, products of these bounds give
linear rows on the voltage–current entries (`port_rlt`), in the manner of the
lifted nonlinear cuts of Coffrin, Hijazi and Van Hentenryck (ref. 20) and of
the product row in the example of Section 3. Both families are implied by the
original constraints, so Lemma 1 still holds.

## 5. Sparsity

The matrix ``M`` of a feeder with thousands of coordinates cannot be handled
as one dense block. Only a small part of it is used: a product appears in a
constraint or in the objective only if both factors belong to the same
component or to the same row of ``A``. The pairs that appear form the
*aggregate sparsity graph*, with one node per coordinate and one edge per
pair. A *clique* is a set of nodes that are all joined to each other, and a
graph is *chordal* if every cycle of four or more nodes has an edge between
two nodes that are not neighbors in the cycle. A tree is chordal, and any
graph becomes chordal after edges are added. If the graph is chordal, or
after it is extended to a chordal graph, the theorem of Grone, Johnson, Sá and Wolkowicz (ref. 6)
applies: a partial Hermitian matrix specified on the cliques of a chordal
graph can be completed to a positive semidefinite matrix if and only if each
clique submatrix is positive semidefinite. Fukuda et al. (ref. 7) turned this
into a method for sparse SDPs, Jabr (ref. 9) and Molzahn et al. (ref. 10)
applied it to OPF, and Vandenberghe and Andersen (ref. 8) give a general
account.

`IVRSDP` applies the theorem in the original coordinates and performs the
elimination of Section 3 inside each clique. For a clique ``\mathcal C`` let
``N_{\mathcal C}`` be the rows of ``N`` on its coordinates. The model has one
matrix ``H_{\mathcal C}\succeq0`` per clique, of the order of the rank of
``N_{\mathcal C}``, defines ``M_{\mathcal C\mathcal C}=T_{\mathcal C}
H_{\mathcal C}T_{\mathcal C}^H`` with ``T_{\mathcal C}`` a basis of the range
of ``N_{\mathcal C}``, and equates the entries that two cliques share.

**Proposition 3 (the decomposition loses nothing).** Suppose the support of
every row of ``A`` and of every product used by a constraint or by the
objective lies in a clique. Then the clique model and the dense model of
Section 3 have the same optimal value.

*Proof.* If ``M=NHN^H`` is feasible for the dense model, its clique
submatrices ``N_{\mathcal C}HN_{\mathcal C}^H`` are feasible for the clique
model with the same objective. Conversely, let the clique matrices be
feasible. They are positive semidefinite and agree on shared entries, so by
the completion theorem there is ``M\succeq0`` with these clique submatrices.
Let ``a`` be a row of ``A``, supported in a clique ``\mathcal C``. Its
restriction annihilates the range of ``N_{\mathcal C}``, so
``aMa^H=a_{\mathcal C}M_{\mathcal C\mathcal C}a_{\mathcal C}^H=0``. For a
positive semidefinite matrix this implies ``aM=0``. Hence ``AM=0``, and by
Proposition 1 ``M=NHN^H`` with ``H\succeq0``. The objective and the
constraints use only clique entries, which the completion leaves
unchanged. ∎

The proposition makes no assumption on the topology. Its hypothesis has a
practical cost: Kirchhoff's law at a bus with many incident branches is one
row whose support holds all their currents, and it forces one large clique. A
long row is therefore replaced by a tree of partial sums with auxiliary
currents, each row of bounded support (`kcl_split_size`). Eliminating the
auxiliary currents returns the original row, so the feasible set of the QCQP
is unchanged, and Proposition 3 then applies to the split system.

## 6. From a solver's answer to a safe bound

Lemma 1 concerns the exact optimal value of the SDP. A solver returns
floating-point numbers that satisfy the optimality conditions to a tolerance,
and on these models it usually stops with the status `ALMOST_OPTIMAL`
([finding 37](oa_findings.md)). Its dual objective is a lower bound only if
its multipliers satisfy the dual constraints without error, which a floating-point solver does
not guarantee. The bound should therefore not depend on the solver being
right.

### A bound from any multipliers

Write the SDP in real variables ``x`` (the entries of the clique matrices) as

```math
\min_x\; c^Tx+c_0\quad\text{s.t.}\quad F_ix+g_i\in K_i,\quad i=1,\dots,p,
```

where each ``K_i`` is a cone: the nonnegative half-line or zero for linear
rows, a second-order cone, or a cone of positive semidefinite matrices. Let
``K_i^*`` be the dual cone, and for multipliers ``y_i\in K_i^*`` define the
Lagrangian

```math
L(x,y)=c^Tx+c_0-\sum_i\langle y_i,F_ix+g_i\rangle
      =\Big(c_0-\sum_i\langle y_i,g_i\rangle\Big)+\rho^Tx,
\qquad \rho=c-\sum_iF_i^Ty_i .
```

**Lemma 2 (safe bound).** Let ``y_i\in K_i^*`` for all ``i``, and let
``[l,u]`` be a box that contains the lift of every feasible point of the
QCQP. Then

```math
LB(y)=c_0-\sum_i\langle y_i,g_i\rangle+\sum_j\min(\rho_jl_j,\rho_ju_j)
\;\le\; f^\star .
```

*Proof.* Let ``z`` be feasible for the QCQP and let ``x`` be its lift, the
entries of the clique submatrices of ``zz^H``. By Lemma 1 and Proposition 3,
``x`` satisfies every conic row, so ``\langle y_i,F_ix+g_i\rangle\ge0`` and
``L(x,y)\le c^Tx+c_0``, which is the objective of ``z``. The lift lies in the
box, and ``LB(y)`` is the minimum of the affine function ``L(\cdot,y)`` over
the box. ∎

The vector ``\rho`` is the residual of dual feasibility. If it is zero,
``LB(y)`` is the dual objective. If it is not, each coordinate is charged
``|\rho_j|`` times the far side of its interval, so the loss is the residual
multiplied by the width of the box. This is the bound of Neumaier and
Shcherbina for linear programs (ref. 22) in conic form; Jansson, Chaykin and
Keil treat semidefinite programs with eigenvalue bounds (ref. 23). The lemma
asks nothing of the multipliers except membership of the dual cones, and so
nothing of the solver's status.

On the worked example of Section 3 the optimal multipliers are ``\nu=2`` on
the load row and ``Y=\tfrac12\begin{bmatrix}1&-1\\-1&1\end{bmatrix}`` on
``H``. They give ``\rho=0`` and ``LB=\nu p-Y_{11}=1``. The code below
evaluates Lemma 2 on the box ``h_{EI}\in[0,4]``, ``h_{II}\in[0,16]`` for these
multipliers and for two perturbed ones, as a solver might return them.

```@example ivrsdp_method
function safe_bound(nu; Y = [0.5 -0.5; -0.5 0.5], box = ((0.0, 4.0), (0.0, 16.0)))
    rho = (1 - nu - 2 * Y[1, 2], nu * r - Y[2, 2])   # residuals on h_EI and h_II
    constant = nu * p - Y[1, 1]
    return constant + sum(min(c * lo, c * hi) for (c, (lo, hi)) in zip(rho, box))
end

bounds = (optimal = safe_bound(2.0), above = safe_bound(2.0 + 1e-6), below = safe_bound(2.0 - 1e-6))
@assert bounds.optimal == 1.0
@assert all(b <= 1.0 for b in bounds)                    # every one is a lower bound
@assert isapprox(1 - bounds.above, 3.25e-6; rtol = 1e-6)
bounds
```

All three values are lower bounds on the optimum 1. A perturbation of
``10^{-6}`` in one multiplier costs 3 to 5 times ``10^{-6}``, the residual
multiplied by the widths of the box.

### Where the box comes from

Lemma 2 needs a box for the lift of feasible points of the QCQP, not for
every point of the relaxed set. This is what makes a finite box available.
The entries of ``H`` are not bounded by any single row of the model, because
after elimination a physical limit is a row on a combination of many entries.
The lift of a feasible state is bounded, however: if ``|y_a|\le m_a``, then
``|(yy^H)_{ab}|\le m_am_b`` and the diagonal is nonnegative.

The magnitudes ``m`` are derived from rows that hold at every feasible state.
Voltage limits, current limits and fixed source magnitudes bound individual
coordinates of ``z``. The circuit laws spread these bounds: a row
``\sum_kc_kz_k=0`` implies ``|z_k|\le\sum_{j\ne k}|c_j|\,m_j/|c_k|`` by the
triangle inequality, and the rule is iterated until no bound improves. The
bounds on ``z`` are carried to the reduced coordinates of each clique.

A consequence is that ``LB(y)`` bounds the optimum of the QCQP and not
necessarily that of the SDP. The relaxed set may contain points outside the
box, and nothing is claimed about them.

### The computation

1. **Project the multipliers.** The solver's conic multipliers are replaced
   by exact members of the dual cones for the floating-point values at hand.
   A second-order cone multiplier has its leading entry raised above an upper
   bound of the norm of the rest. A semidefinite multiplier receives a
   diagonal shift, and a floating-point Cholesky factorization with an a
   priori backward error bound shows that the shifted matrix is positive
   semidefinite. If that fails, the multiplier is set to zero, which is
   always valid.
2. **Evaluate with error bounds.** The residual ``\rho`` and the constant are
   accumulated together with a bound on their rounding error (round to
   nearest, with the classical ``\gamma_k`` bounds). The box minimum uses the
   worst coefficient within that error, and the error of the final sum is
   subtracted.
3. **Repair the linear multipliers.** With the conic multipliers fixed,
   ``LB`` is a concave piecewise-linear function of the multipliers of the
   linear rows, and maximizing it is a linear program. Its solution is
   evaluated by step 2 like any other multipliers, so the accuracy of the
   linear program affects the strength of the bound and not its validity. The
   repair is run only when the safe bound trails the solver's dual objective
   by more than a threshold, and the larger of the two bounds is kept.

If a coordinate with a nonzero residual has no finite bound on the side that
matters, the bound is ``-\infty`` and the result reports the number of such
coordinates.

## 7. What the bound proves

The safe bound states that no feasible point of the model has an objective
below ``LB``, under the following conditions, which the code does not verify:

- the mapping from the network data to the rows of the model is correct;
- the magnitude rows used for the box hold at every feasible state, and
  feasible states lie in the computed null space (the basis ``N`` is computed
  in floating point);
- the floating-point operations conform to the error model.

For these reasons the result is called a safe bound and not a verified or
certified one, and results carry `bound_certified=false`. The solver's own
`solver_objective_bound` is weaker evidence still: it is the number a
solver reports, with no correction.

A lower bound says how much cheaper than a candidate any feasible point could
be. It does not say that the candidate is feasible. A gap needs an upper
bound from a feasible point, and a local solver satisfies its equations only
to a tolerance. With default Ipopt tolerances, the candidate's objective was
optimistic by about ``10^{-5}`` relative, enough to make small gaps negative
([finding 40](oa_findings.md)). The gaps of Section 9 use local solves at
tolerance ``10^{-10}``; the [bracket](certificates.md) replaces the
candidate by a point whose feasibility is checked by an existence test.

The matrix returned by the solver need not have rank one, and a voltage
profile read from it need not be feasible. `rank_ratio` and the recovered
candidate are diagnostics. The bound does not depend on them.

## 8. The recommended configuration

The following settings gave the smallest safe-bound gaps in the experiments
of Section 9. They are the defaults of `IVRSDP()` and of
`safe_bound_portfolio`, except for the repair solver, which must be supplied.

| Choice | Setting | Reason |
|:--|:--|:--|
| Decomposition | chordal, minimum-degree ordering, cliques merged up to order 32 | Proposition 3; dense blocks do not scale |
| Kirchhoff rows | split above 6 coordinates (`kcl_split_size=6`) | bounds the clique order at buses with many branches |
| Basis | independent physical coordinates per clique, sparse elimination | keeps currents as coordinates and preserves structural zeros |
| Scaling | per-unit by voltage region, clique coordinates normalized | neutral voltages can be ``10^{-12}`` of phase voltages |
| Cone | real symmetric embedding of the Hermitian blocks | supported by the open-source solver |
| Strengthening | `current_bounds=true`, `port_rlt=true` | Section 4 |
| Solver | Clarabel with `oa_solver_options(:clarabel)` (static regularization ``10^{-7}``, iterative refinement) | the settings of the panels in Section 9; found necessary for the outer approximation on larger feeders |
| Safe bound | on, with linear-program repair at threshold ``2\times10^{-4}`` | Section 6 |
| Upper bound | local solve at tolerance ``10^{-10}`` | Section 7 |

```julia
using FormulationLab, Clarabel

portfolio = safe_bound_portfolio(network, Clarabel.Optimizer;
    s_base = 1e4, objective = :source_import, methods = (:ivrsdp,),
    repair_optimizer = Clarabel.Optimizer)
portfolio.bound                      # safe lower bound, W

# or step by step, keeping the build:
build  = build_sdp_opf(network, Clarabel.Optimizer;
    options = SDPOptions(s_base = 1e4, objective = :source_import))
result = solve_sdp_opf(build; solver_options = oa_solver_options(:clarabel),
    repair_optimizer = Clarabel.Optimizer, repair_threshold = 2e-4)
safe = result.numerical_diagnostics[:safe_bound]
safe.bound, safe.unboxed, safe.repaired
```

The repair needs a linear programming solver; the panels used Clarabel or
Mosek for it. The choice of
basis is the one place where coordinates plausibly matter for accuracy. Gan
and Low attribute the ill-conditioning of their bus-injection relaxation to
differences of nearly equal voltages and avoid it with branch-flow variables
(ref. 11). Keeping currents as coordinates avoids the same differences, but we
have run no controlled comparison against a voltage-only basis, so this is a
motivation and not a result.

## 9. Evidence on low-voltage feeders

The numbers below are from the panels of 7 December 2026, recorded as
[findings 37 to 41](oa_findings.md) and produced by
`examples/oa/run_sdp_panel.jl`. They were not rerun for this page. The
feeders are reduced four-wire ENWL low-voltage feeders; the data are not part
of the repository. The objective is the active power imported at the source.
*DER ×2* doubles the active-power capacity of the distributed generation,
*``i_{max}`` ×0.8* derates the current limits, and *load ×1.2* scales the
loads. The gap is ``(UB-LB)/|UB|`` in percent, with ``LB`` the safe bound and
``UB`` the objective of a local solution at tolerance ``10^{-10}``.

| Feeder | base | DER ×2 | DER ×2, ``i_{max}`` ×0.8 | load ×1.2 |
|:--|:--|:--|:--|:--|
| 18_9 | 0.0043 | 0.0020 | 0.0005 | 0.0045 |
| 19_4 | 0.0044 | 0.0011 | 0.0009 | 0.0090 |
| 13_4 | 0.0122 | 0.020 | 0.017 | 0.054 |
| 2_4 | 0.0027 | 0.179 | 0.0087 | 0.0065 |
| 8_2 | 0.028 | 0.412 | 0.331 | 0.096 |

Four observations follow.

- **Most gaps are a few thousandths of a percent.** The exceptions are 2_4
  and 8_2 under doubled generation, at 0.18 % and 0.41 %. In these two cases
  the reduced Lagrangian Hessian of the local solution has negative
  curvature, so that the bound of the multiplier note is not usable
  ([bracket](certificates.md)). By the dual view of Section 2, what remains
  there, apart from the loss of the safe bound, is the gap of the first-order
  relaxation with these cuts, and better multipliers cannot close it.
- **The loss from making the bound safe is small after repair.** On 8_2 with
  load ×1.2 the solver's dual objective gave 0.12 % and the safe bound 0.79 %
  before repair. Repair brought it to 0.16 % (Mosek) or 0.20 % (Clarabel),
  and the final panel records 0.096 %. Part of the loss came from residuals
  of about ``2\times10^{-8}`` on very many diagonal entries, the rest from
  projecting the multipliers.
- **Time.** In the panel of finding 37, build and solve took 1 to 16 s on 12
  of 14 feeders. With the settings of Section 8 the base cases of 13_4 and
  8_2 took 41 s and 61 s in total.
- **It is not always the best bound.** The outer approximation
  [IVROA](oa.md), whose solver bound is weaker on every case of the panel,
  gave a larger safe bound on 13_4 in every scenario and on 8_2 in the base
  case.
  `safe_bound_portfolio` returns the larger of the two.

These results describe these feeders, scenarios and this objective. They are
gaps against a local solution of the exact four-wire model, not statements of
exactness.

## 10. Related work

### The relaxation

Dall'Anese, Zhu and Giannakis (ref. 13) lift the bus
voltages of a three-phase network and obtain the first multiphase SDP
relaxation. Gan and Low (ref. 11) restrict the voltage matrix to the cliques
of a radial network and introduce an equivalent branch-flow form whose blocks
hold the voltages, power and current of one line; Bose et al. (ref. 14) prove
the equivalence of such relaxations in the single-phase case. By the
corollary of Section 3, `IVRSDP` has the value of these relaxations on the
networks they cover.

### Connections and devices

Zhao, Dall'Anese and Low (ref. 12) add delta
connections through a second semidefinite matrix of voltages and delta
currents. Zhou et al. (ref. 15) observe that the relaxation then often fails
to return a rank-one solution and trace this to non-unique solutions. Wang
and Yu (ref. 17), Liu et al. (ref. 18) and Bazrafshan, Gatsis and Zhu
(ref. 16) treat chordal decomposition, rank recovery and voltage regulators.
Here a delta coil current is a coordinate of the state, and Section 3 shows
that the separate matrix is a block of the joint one.

### Neutral conductors

Most multiphase relaxations assume that the neutral
has been removed by Kron reduction, which presumes it is grounded at every
bus. Usman et al. (refs. 25, 26) keep the neutral in a bus-injection SDP with
ZIP loads and grounding impedances and report numerical exactness for ranges
of parameters. Claeys, Geth and Deconinck (ref. 24) formulate the exact
four-wire problem in currents and voltages and show that the power–voltage
form admits spurious solutions when a neutral voltage is zero; Geth (ref. 27)
shows the corresponding relaxation gap and closes it on a two-bus example
with added equalities. In the current–voltage lift those equalities are
instances of ``AM=0`` and hold by Proposition 1.

### Exactness results

Zhou, Chen and Low (ref. 28) prove exactness for radial
multiphase wye networks when the buses that carry cost or binding injection
limits are not adjacent. No sufficient condition is known for networks with
explicit neutrals, delta devices and transformers. This is why most of the
literature reports whether the computed matrix has numerical rank one, while
we report a gap against a local solution: the gap is defined whether or not
the relaxation is exact.

### Bounds that survive floating point

Molzahn, Lesieutre and DeMarco test
global optimality by substituting a local solution's multipliers into the
dual of the SDP, Barzegar, Molzahn and Su (ref. 29) re-optimize part of them,
and learned dual proxies (ref. 30) construct dual-feasible points; the
multiplier note discusses these. They establish dual feasibility in floating
point. We found no OPF study that bounds the effect of a dual residual over a
box in the manner of refs. 22 and 23. That search was limited (abstracts and
search summaries, December 2026), so this is an observation about what we
found and not a claim of priority.

| Work | Lifted variables | Neutral | Delta | Decomposition | Reported evidence |
|:--|:--|:--|:--|:--|:--|
| Dall'Anese et al. (ref. 13) | bus voltages | not modeled | no | areas, for distributed solution | rank of the solution |
| Gan and Low (ref. 11) | voltages on cliques; line blocks | not modeled | no | radial cliques | numerical exactness |
| Zhao et al. (ref. 12) | voltages, plus delta block | not modeled | yes | radial | numerical exactness |
| Usman et al. (refs. 25, 26) | bus voltages | explicit | yes (ref. 26) | not reported in the abstracts | numerical exactness |
| `IVRSDP` | reduced currents and voltages | explicit | yes | chordal, local elimination | safe-bound gap to a local solution |

## 11. How the claims are checked

- The worked example of Section 3 runs when this page is built, and the two
  assertions compare the current–voltage and bus-injection forms.
- The analytical suite in `test/sdp_tests.jl` covers two-bus circuits with
  known solutions, floating neutrals with mutual impedance, delta loads,
  generator capability and fixed transformers.
- The containment tests in `test/ac_validation_tests.jl` lift exact
  solutions into audited dense and chordal builds and check that every row
  holds ([AC containment](ac_validation.md)). `test/certificate_tests.jl`
  checks the safe bound of an `IVRSDP` solve against a feasible objective,
  and `test/oa_safe_bound_tests.jl` checks the safe-bound arithmetic on
  small conic models with known optima ([finding 40](oa_findings.md)).

These checks establish consistency on their cases. They do not prove the
unverified steps of Section 7.

## 12. Open problems

- **The remaining gap.** On 2_4 and 8_2 under doubled generation the gap is
  that of the first-order relaxation. Bound tightening, which shrinks the
  boxes used by the cuts and by the safe bound, and second-order moment
  blocks at a few buses are the candidates. Neither has been tested on
  four-wire networks.
- **The box.** The safe bound loses the residual times the box width. The
  magnitudes come from the triangle inequality and are loose for neutral
  voltages and currents.
- **Verification.** The unverified steps of Section 7 would need an interval
  enclosure of the null space and a checked mapping from the data.
- **Conditioning.** The effect of the basis on solver accuracy is a
  hypothesis (Section 8). A comparison with a voltage-only basis on the same
  feeders would test it.
- **Joint versus separate blocks.** Section 3 shows that the joint matrix is
  at least as tight as separate delta blocks. Whether it is strictly tighter
  on practical feeders is not known.
- **Nonlinear loads and controls.** Load envelopes add a relaxation that this
  note does not quantify, and tap positions are fixed.

## References

1. N. Z. Shor, "Quadratic optimization problems," *Soviet Journal of Computer
   and Systems Sciences*, 25, 1–11, 1987.
2. J. Lavaei and S. H. Low,
   ["Zero duality gap in optimal power flow problem"](https://doi.org/10.1109/TPWRS.2011.2160974),
   *IEEE Trans. Power Systems*, 2012.
3. S. H. Low,
   ["Convex relaxation of optimal power flow, part I"](https://doi.org/10.1109/TCNS.2014.2309732),
   *IEEE Trans. Control of Network Systems*, 2014.
4. D. K. Molzahn and I. A. Hiskens,
   ["A survey of relaxations and approximations of the power flow equations"](https://molzahn.github.io/pubs/molzahn_hiskens-fnt2019.pdf),
   *Foundations and Trends in Electric Energy Systems*, 2019.
5. H. D. Sherali and W. P. Adams, *A Reformulation-Linearization Technique
   for Solving Discrete and Continuous Nonconvex Problems*, Kluwer, 1999.
6. R. Grone, C. R. Johnson, E. M. Sá and H. Wolkowicz,
   ["Positive definite completions of partial Hermitian matrices"](https://doi.org/10.1016/0024-3795(84)90207-6),
   *Linear Algebra and its Applications*, 1984.
7. M. Fukuda, M. Kojima, K. Murota and K. Nakata,
   ["Exploiting sparsity in semidefinite programming via matrix completion I"](https://doi.org/10.1137/S1052623400366218),
   *SIAM J. Optimization*, 2001.
8. L. Vandenberghe and M. S. Andersen,
   ["Chordal graphs and semidefinite optimization"](https://doi.org/10.1561/2400000006),
   *Foundations and Trends in Optimization*, 2015.
9. R. A. Jabr,
   ["Exploiting sparsity in SDP relaxations of the OPF problem"](https://doi.org/10.1109/TPWRS.2011.2170772),
   *IEEE Trans. Power Systems*, 2012.
10. D. K. Molzahn, J. T. Holzer, B. C. Lesieutre and C. L. DeMarco,
    ["Implementation of a large-scale optimal power flow solver based on semidefinite programming"](https://molzahn.github.io/pubs/molzahn_holzer_lesieutre_demarco-large_scale_sdp_opf.pdf),
    *IEEE Trans. Power Systems*, 2013.
11. L. Gan and S. H. Low,
    ["Convex relaxations and linear approximation for optimal power flow in multiphase radial networks"](https://arxiv.org/abs/1406.3054),
    *Power Systems Computation Conference*, 2014.
12. C. Zhao, E. Dall'Anese and S. H. Low,
    ["Convex relaxation of OPF in multiphase radial networks with wye and delta connections"](https://www.nrel.gov/docs/fy17osti/68859.pdf),
    2017.
13. E. Dall'Anese, H. Zhu and G. B. Giannakis,
    ["Distributed optimal power flow for smart microgrids"](https://arxiv.org/abs/1211.5856),
    *IEEE Trans. Smart Grid*, 2013.
14. S. Bose, S. H. Low, T. Teeraratkul and B. Hassibi,
    ["Equivalent relaxations of optimal power flow"](https://arxiv.org/abs/1401.1876),
    *IEEE Trans. Automatic Control*, 2015.
15. F. Zhou, A. S. Zamzam, S. H. Low and N. D. Sidiropoulos,
    ["Exactness of OPF relaxation on three-phase radial networks with delta connections"](https://arxiv.org/abs/2005.07803),
    *IEEE Trans. Smart Grid*, 2021.
16. M. Bazrafshan, N. Gatsis and H. Zhu,
    ["Optimal power flow with step-voltage regulators in multi-phase distribution networks"](https://arxiv.org/abs/1901.04566),
    *IEEE Trans. Power Systems*, 2019.
17. W. Wang and N. Yu,
    ["Chordal conversion based convex iteration algorithm for three-phase optimal power flow problems"](https://doi.org/10.1109/TPWRS.2017.2735942),
    *IEEE Trans. Power Systems*, 2018.
18. Y. Liu, J. Li, L. Wu and T. Ortmeyer,
    ["Chordal relaxation based ACOPF for unbalanced distribution systems with DERs and voltage regulation devices"](https://doi.org/10.1109/TPWRS.2017.2707564),
    *IEEE Trans. Power Systems*, 2018.
19. S. Claeys, G. Deconinck and F. Geth,
    ["Voltage-dependent load models in unbalanced optimal power flow using power cones"](https://doi.org/10.1109/TSG.2021.3052576),
    *IEEE Trans. Smart Grid*, 2021.
20. C. Coffrin, H. L. Hijazi and P. Van Hentenryck,
    ["Strengthening the SDP relaxation of AC power flows with convex envelopes, bound tightening, and lifted nonlinear cuts"](https://arxiv.org/abs/1512.04644),
    *IEEE Trans. Power Systems*, 2017.
21. P. J. Goulart and Y. Chen,
    ["Clarabel: an interior-point solver for conic programs with quadratic objectives"](https://arxiv.org/abs/2405.12762),
    2024.
22. A. Neumaier and O. Shcherbina,
    ["Safe bounds in linear and mixed-integer linear programming"](https://doi.org/10.1007/s10107-003-0433-3),
    *Mathematical Programming*, 2004.
23. C. Jansson, D. Chaykin and C. Keil,
    ["Rigorous error bounds for the optimal value in semidefinite programming"](https://doi.org/10.1137/050622870),
    *SIAM J. Numerical Analysis*, 2007.
24. S. Claeys, F. Geth and G. Deconinck,
    ["Optimal power flow in four-wire distribution networks: formulation and benchmarking"](https://arxiv.org/abs/2204.08126),
    *Electric Power Systems Research*, 2022.
25. M. Usman, A. Cervi, M. Coppo, F. Bignucolo and R. Turri,
    ["Centralized OPF in unbalanced multi-phase neutral equipped distribution networks hosting ZIP loads"](https://doaj.org/article/cdc05a0ed711438fb0e796302e3b2349),
    *IEEE Access*, 2019.
26. M. Usman, A. Cervi, M. Coppo, F. Bignucolo and R. Turri,
    ["Cheap conic OPF models for low-voltage active distribution networks"](https://doi.org/10.1109/ACCESS.2020.2998054),
    *IEEE Access*, 2020.
27. F. Geth,
    ["Pitfalls of zero voltage values in optimal power flow problems"](https://arxiv.org/abs/2211.03969),
    2022.
28. F. Zhou, Y. Chen and S. H. Low,
    ["Sufficient conditions for exact semidefinite relaxation of optimal power flow in unbalanced multiphase radial networks"](https://arxiv.org/abs/1910.08258),
    *IEEE Conference on Decision and Control*, 2019.
29. A. Barzegar, D. K. Molzahn and R. Su,
    ["A method for quickly bounding the optimal objective value of an OPF problem using a semidefinite relaxation and a local solution"](https://arxiv.org/abs/1808.04557),
    2019.
30. ["Dual conic proxy for semidefinite relaxation of AC optimal power flow"](https://arxiv.org/abs/2502.06978),
    arXiv:2502.06978, 2025.

For the component equations see the [IVR semidefinite relaxation](sdp.md);
for the numerical options, [SDP numerical profiles](sdp_numerics.md); for the
lineage of the other formulations, [literature and lineage](literature.md).
