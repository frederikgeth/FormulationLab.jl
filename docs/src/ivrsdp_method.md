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
are all determined by its voltages, and with the same device constraints and
none of the strengthening rows of Section 4, it has the same optimal value as
the bus-injection SDP of the literature (Proposition 2). With those rows, which
the package adds by default, its value can only be higher. This package adds the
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
| Neutral, Kron reduction | The neutral is the return conductor of a four-wire network. Kron reduction is the elimination of variables by a Schur complement. Applied to line impedance matrices, it is commonly used to remove the neutral under the assumption that the neutral is grounded, at zero voltage, at every bus. |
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

### A two-wire example: which laws survive the relaxation

The zero-voltage example of Geth (ref. 27) shows what Proposition 1 does on a
physical circuit. A source at bus ``i`` holds the phase at ``E=1`` pu and its
neutral at 0 V; the neutral is grounded only there. A two-wire line with series
impedance ``Z_\ell`` connects it to bus ``j``, where a constant-power load
draws ``S=1+j0.5`` pu between phase and neutral. The load neutral is not
grounded. The line data (in per unit) are
``R_\ell=0.05\begin{bmatrix}1&0.1\\0.1&1\end{bmatrix}`` and
``X_\ell=0.04\begin{bmatrix}1&0.5\\0.5&1\end{bmatrix}``, and the phase
voltage at ``j`` must lie between 0.9 and 1.1 pu.

Let ``I`` be the load current. The load draws ``I`` on the phase and returns
it on the neutral, and with no line shunts the line carries the same currents.
Ohm's law then fixes the receiving voltages:

```math
I_\ell=\begin{bmatrix}I\\-I\end{bmatrix},\qquad
U_j=\begin{bmatrix}E\\0\end{bmatrix}-Z_\ell\begin{bmatrix}I\\-I\end{bmatrix}.
```

These two equations are ``z=Ny`` written in electrical terms. The package
starts from seven complex coordinates (source and receiving voltages, line-end
currents and the load current) and the linear laws leave two, ``y=(E,I)``. The
lifted matrix

```math
H=\begin{bmatrix}h_{EE}&h_{EI}\\\overline{h_{EI}}&h_{II}\end{bmatrix}\succeq0
```

has four real entries. The source fixes one, ``h_{EE}=1``. The load power is
``(U_{j,a}-U_{j,n})\bar I=(E-2z'I)\bar I=S`` with ``z'=z_{11}-z_{12}``, which
in the lifted variables is the linear row ``h_{EI}-2z'h_{II}=S``; it fixes two
more real combinations. What remains is one degree of freedom, limited by
``h_{II}\ge|h_{EI}|^2``. As in the one-line example below, the relaxation
keeps a segment of points, and the objective selects one end. Two is the
dimension after the linear circuit laws and before the quadratic device
equations; it is not the number of degrees of freedom of the OPF.

The example also shows why eliminating before lifting matters. Let ``r_n`` be
the current-balance residual at the ungrounded neutral of bus ``j``. A
formulation that keeps only the power form of Kirchhoff's law imposes
``U_{j,n}\overline{r_n}=0``, which says nothing when ``U_{j,n}=0``. The
off-diagonal product ``U_{j,a}\overline{r_n}=0`` still tests the balance, and
so does the device law that the load's phase current returns through its
neutral. Geth shows that a branch-flow relaxation that imposes only the
diagonal power balance admits a spurious point with ``U_{j,n}=0``, 6.56 %
below the physical import, and that the matrix form of Kirchhoff's law
together with current conservation in the device excludes it. In `IVRSDP`
``r_n=0`` is a row of ``A``, so every product with it holds by Proposition 1.

The code below builds the case and solves it with the exact model `IVRNLP`,
with `IVRSDP` and with the package's branch-flow relaxation, which imposes the
matrix form of Kirchhoff's law.

```@example ivrsdp_method
using FormulationLab, Clarabel, Ipopt

function zero_voltage_case()
    t = ["a", "n"]
    lc = Dict{String,Any}("R_series_1_1" => 0.05, "R_series_1_2" => 0.005, "R_series_2_2" => 0.05,
                          "X_series_1_1" => 0.04, "X_series_1_2" => 0.02, "X_series_2_2" => 0.04)
    Dict{String,Any}(
        "terminal_conventions" => Dict{String,Any}("phase" => ["a"], "neutral" => ["n"]),
        "bus" => Dict(
            "i" => Dict{String,Any}("terminal_names" => copy(t), "perfectly_grounded_terminals" => ["n"]),
            "j" => Dict{String,Any}("terminal_names" => copy(t), "perfectly_grounded_terminals" => String[],
                                    "v_min" => [0.9, 0.0], "v_max" => [1.1, 1.1])),
        "linecode" => Dict("lc" => lc),
        "line" => Dict("l" => Dict{String,Any}("bus_from" => "i", "bus_to" => "j",
            "terminal_map_from" => copy(t), "terminal_map_to" => copy(t), "linecode" => "lc")),
        "voltage_source" => Dict("s" => Dict{String,Any}("bus" => "i", "terminal_map" => copy(t),
            "configuration" => "SINGLE_PHASE", "v_magnitude" => [1.0, 0.0], "v_angle" => [0.0, 0.0])),
        "load" => Dict("d" => Dict{String,Any}("bus" => "j", "terminal_map" => copy(t),
            "configuration" => "SINGLE_PHASE", "model" => "constant_power",
            "p_nom" => [1.0], "q_nom" => [0.5])))
end

net = zero_voltage_case()
sdp = build_sdp_opf(net, Clarabel.Optimizer; options = SDPOptions(s_base = 1.0, objective = :source_import))
relaxed = solve_sdp_opf(sdp; solver_options = oa_solver_options(:clarabel))
exact = solve_ivr_nlp_opf(build_opf(net, IVRNLP(s_base = 1.0, objective = :source_import);
                                    optimizer = Ipopt.Optimizer);
                          solver_options = ivr_ipopt_options(tol = 1e-10, constr_viol_tol = 1e-10))
bfm = solve_branch_flow_sdp(build_opf(net, BranchFlowSDP(s_base = 1.0, objective = :source_import);
                                      optimizer = Clarabel.Optimizer);
                            solver_options = oa_solver_options(:clarabel))
d = sdp.numerical_diagnostics
@assert (d[:state_dimension], size(sdp.nullspace, 2)) == (7, 2)
@assert isapprox(exact.objective, 1.147226; atol = 1e-6)            # Geth, ref. 27
@assert isapprox(relaxed.objective, exact.objective; rtol = 1e-6)
@assert isapprox(bfm.objective, exact.objective; rtol = 1e-6)
(coordinates = d[:state_dimension], after_linear_laws = size(sdp.nullspace, 2),
 IVRNLP = exact.objective, IVRSDP = relaxed.objective, BranchFlowSDP = bfm.objective)
```

All three give the physical import of 1.147226 pu. Matching the optimal value
is a narrower claim than recovering the feasible set: the relaxed set still
contains a segment of points. The case has no current limits, so the safe
bound of Section 6 has no finite box here and is ``-\infty``; the value shown
for `IVRSDP` is the solver's.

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

The corollary compares relaxations with the same lifted rows. A published
bus-injection SDP and `IVRSDP` have the same value only when they impose the
same device constraints, with the same dispatch conventions (Section 4), and
when neither adds rows the other lacks. `IVRSDP` adds the strengthening rows of
Section 4 by default (`current_bounds=true`, `port_rlt=true`). They hold at
every feasible point of the QCQP, so they keep Lemma 1, but the SDP rows do not
imply them, so they can raise the bound. The equality therefore holds for the
unstrengthened formulation, and the default is at least as tight.

The assumption of the corollary is that the voltage projection is injective on
the null space of ``A``: the linear laws admit no nonzero change of currents
that leaves every voltage unchanged. To check it for a device, ask whether its
currents can change while all voltages stay fixed. That cannot happen for a
line (Ohm's law), for a constant-impedance device, or for a single device whose
terminal currents are the only unknown currents at its terminals, since
Kirchhoff's law then determines them. A single phase-to-phase coil has no
such mode either, and neither does a perfectly grounded terminal, whose
Kirchhoff row is dropped rather than given a free current. It can happen in
two situations that are common in distribution networks:

- two dispatchable devices share a terminal, so that only the sum of their
  currents is determined: one can carry more current and the other less;
- a closed delta device has three coils, and a current circulating around the
  delta changes the coil currents without changing any terminal current.

In these cases the reduced state contains current coordinates next to the
voltages, and ``H`` is a joint matrix of voltages and those currents. The
relaxations of the literature for delta devices (refs. 12, 15) use separate
blocks: a voltage matrix and, for each bus, a matrix of the bus voltages and
the delta currents. The two blocks share the bus-voltage entries. The joint
lift differs from them in two ways, and the next subsection shows that only
one of the two changes the bound.

For a network of wye devices with one device per bus and the strengthening
rows switched off, the corollary shows that `IVRSDP` is the bus-injection SDP
of the literature in other coordinates, with the same value when the device
constraints match. The coordinates decide which devices can be modeled
(Section 4) and how the solver behaves (Section 8).

### Joint and separate blocks for delta devices

Joint semidefiniteness adds nothing by itself. The separate blocks overlap
only in the bus voltages, which is a chordal pattern, so the completion
theorem of Section 5 applies: whenever the separate blocks are positive
semidefinite and agree on the shared entries, a joint positive semidefinite
matrix with the same blocks exists.

The products of Kirchhoff's law do add something. Refs. 12 and 15 impose
Kirchhoff's current law as a power balance per phase, which is the diagonal
of the product of the law with the conjugate bus voltages. Proposition 1
imposes the product of the law with every coordinate: the off-diagonal
voltage products, and the products with the delta currents.

We measured the difference with `examples/oa/delta_block_experiment.jl` on 96
instances of a two-bus, three-wire network with a delta constant-power load
and a delta generator at the second bus. The instances vary the line
impedance, the load, the generator capacity and the upper voltage limit. The
script builds both relaxations by hand rather than through `IVRSDP`; in both,
the generator's limits apply to its coil powers, as in the exact model
`IVRNLP` (Section 4 discusses the convention). All values are in per unit and
are Clarabel's objective values, not safe bounds.

| Comparison over the 96 instances | Result |
|:--|:--|
| Joint lift minus separate blocks | never negative; above ``10^{-4}`` in 67 instances; largest 0.0089 |
| Separate blocks minus one full matrix with the same rows | at most ``1.1\times10^{-5}`` in magnitude |
| Largest primal–dual objective difference of a solve (solver noise) | ``2.6\times10^{-6}`` |
| Best local solution minus joint lift | above ``10^{-4}`` in 59 instances; largest 0.48 |

The second row is the control: a single matrix over the whole state with the
rows of the separate formulation gives the separate value, as the completion
theorem predicts. The gain of the joint lift therefore comes from the
Kirchhoff products. It is real and small: at most 0.0089 pu where the gap to
the best local solution is up to 0.48 pu. The large gaps occur with tripled
line impedance, generation above the load and a voltage limit of 1.05 pu,
that is, under export against a binding voltage limit. The local solutions
are the best of four Ipopt starts and are not proven global, so the gaps are
upper estimates of the relaxation gap. The experiment compares the two
constructions; it is not a measurement of `IVRSDP` itself.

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

### Dispatch convention for delta devices

A three-terminal delta generator has three coils and three conductors, and its
power limits can refer to either. The two choices define different OPF
problems. `IVRNLP`, `IVROA`, LinIVR, BMOPFTools and, by default, `IVRSDP` apply
the limits of a delta generator to its coil powers; `IVRSDP` with
`delta_dispatch=:conductor` (its default before December 2026) and
`BranchFlowSDP` apply them to conductor powers. For three-leg inverters,
`IVRNLP`, `IVROA` and `IVRSDP` use conductor powers and LinIVR uses coil
powers. A relaxation bounds the exact model only if it uses the same
convention, and a result records its conventions so that validation and
export read its currents correctly. In a test case of `test/certificate_tests.jl`, a delta generator
may export 1 kW on coil ab and nothing on the other coils. The exact model
exports almost all of it; `IVRSDP` with the conductor convention returns
0 W, because it excludes that dispatch, and a point of the exact model
violates its rows by ``6\times10^{-4}``. Under the coil convention the point
satisfies every row to ``10^{-10}`` and the safe bound lies below its
objective. `safe_bound_portfolio` and the [bracket](certificates.md) refuse
`sdp_options` that would make IVRSDP bound a different OPF from IVROA or
IVRNLP. The feeders
of Section 9 have no delta generators, so their results do not depend on this
choice.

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

### How large the conic program is

Two reductions decide what the solver sees. Enforcing the linear laws
restricts the lifted matrix of the ``n`` physical coordinates to a face that a
Hermitian matrix of order ``k=n-\operatorname{rank}A`` represents
(Proposition 1). The chordal decomposition then replaces that one block by one
block per clique, of order ``r_{\mathcal C}=\operatorname{rank}N_{\mathcal C}``,
with the shared entries equated. The global order ``k`` measures how much
electrical redundancy the linear laws remove. The local orders
``r_{\mathcal C}`` are the blocks the solver works with. Each interior-point
iteration factorizes every block, at a cost that grows with the cube of its
side, and solves a linear system in the equality rows.

On the 538-bus feeder 8_2, with the default options:

| Quantity | Value |
|:--|--:|
| Physical coordinates ``n`` (complex, after splitting Kirchhoff rows) | 4,734 |
| Real entries of a dense lift of them, ``n^2`` | 22.4 million |
| Order after the linear laws, ``k`` | 381 |
| Real entries of one block of order ``k``, ``k^2`` | 145,161 |
| Blocks of the chordal decomposition | 311 |
| Their orders ``r_{\mathcal C}`` | 4 to 23 |
| ``\sum_{\mathcal C} r_{\mathcal C}^2`` (Hermitian entries, overlaps counted) | 21,578 |
| Scalar variables of the JuMP model (real embedding and auxiliaries) | 45,638 |

To see what each reduction buys, we built the same relaxation three ways on
five feeders and solved it with Clarabel (`examples/oa/run_ivrsdp_ablation.sh`,
one process per run, base scenario): one block of order ``k``, the chordal
decomposition without splitting Kirchhoff rows, and the default. By
Propositions 1 and 3 the three have the same optimal value, so the differences
are of cost only. A dense lift of all ``n`` coordinates, with the circuit laws
as rows, was not built.

| Feeder | Buses | ``n`` | ``k`` | Default blocks (largest ``r_{\mathcal C}``) | Sum of cubed real block sides, one block / default | Solve time (s), one block / default | Peak memory (GiB), one block / default |
|:--|--:|--:|--:|--:|--:|--:|--:|
| 13_1 | 77 | 672 | 59 | 41 (12) | ``1.6\times10^{6}`` / ``1.1\times10^{5}`` | 819 / 0.95 | 5.1 / 1.9 |
| 18_9 | 96 | 829 | 64 | 46 (11) | ``2.1\times10^{6}`` / ``1.5\times10^{5}`` | 1,405 / 1.6 | 7.2 / 2.0 |
| 2_4 | 241 | 2,070 | 145 | 117 (11) | ``2.4\times10^{7}`` / ``3.9\times10^{5}`` | not solved / 3.9 | 5.6 (build) / 2.6 |
| 13_4 | 178 | 1,803 | 218 | 173 (20) | ``8.3\times10^{7}`` / ``1.2\times10^{6}`` | not solved / 32 | 7.9 (build) / 3.2 |
| 8_2 | 538 | 4,734 | 381 | 311 (23) | ``4.4\times10^{8}`` / ``1.7\times10^{6}`` | not solved / 47 | 18.0 (build) / 5.3 |

The single block was solved only on the two smallest feeders, where it took
13 and 23 minutes against one to two seconds; on the others it was built and
measured, and building it alone took 18.0 GiB on 8_2. Splitting Kirchhoff rows
changes nothing on the first three feeders, which have no buses with more than
six incident currents. On 13_4 the run without splitting was killed by the
operating system. On 8_2 its largest block has order 44 instead of 23, the sum
of cubed sides is ten times larger, peak memory was 27.2 GiB, and the solve ran
for 14 hours of wall-clock time against 47 s; the machine may have slept during
that run, so the time is not a measurement.

The single-block solves end with status `OPTIMAL` and dual objectives within
``10^{-8}`` of the local optimum, while the default ends `ALMOST_OPTIMAL` about
``10^{-4}`` relative below it. On these two feeders the relaxation itself is
therefore tight to the solver's accuracy, and the gap reported in Section 9
comes from the chordal solve stopping early and from the step that makes the
bound safe.

The same runs include the package's branch-flow relaxation, which has one
block per line of order at most 8 and imposes the matrix form of Kirchhoff's
law. It was slower than `IVRSDP` on the three smaller feeders and faster on
13_4 and 8_2 (8 s against 32 s, and 30 s against 47 s), with lower peak memory
there, and the dual objectives of the two differ by less than 0.5 W. These
measurements do not show that `IVRSDP` is faster than a local branch-flow
relaxation. The agreement holds for the base scenario of these feeders only:
on 2_4 with doubled DER the branch-flow gap was 1.78 % against 0.18 %, because
the local blocks do not couple the currents that meet at a bus
([finding 56](oa_findings.md)). The full tables,
with iterations, equality rows and the branch-flow runs, are on the
[SDP structure and scaling](sdp_performance.md) page.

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

This is the `:rounded` method, used for the results of Section 9. The default is
now the cheaper `multiplier_bound`, which rebuilds the semidefinite multipliers
from the linear ones and does not bound rounding errors; see
[numerical profiles](sdp_numerics.md#Safe-bound).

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

- the mapping from the network data to the rows of the model is correct, and
  the model encodes the OPF the candidate solves (the same device conventions
  and limits, Section 4);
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

## 8. Coordinates and solver accuracy

By Proposition 2 the choice of coordinates does not change the relaxation. It
does change the numbers the solver works with. Gan and Low observed that their
bus-injection relaxation was ill-conditioned and attributed this to
differences of nearly equal voltages; their branch-flow form, which carries
the line currents, avoids them (ref. 11). The same reasoning applies inside a
clique here: the current of a short line is the difference of two nearly equal
voltages divided by a small impedance, so writing it in voltage coordinates
needs a large coefficient.

We tested this with `examples/oa/clique_coordinate_experiment.jl`. Each clique
needs a set of independent coordinates. The default (`:pivoted`) takes them by
column-pivoted QR. Two experimental policies prefer voltages or currents and
complete the set with the other kind. A preferred row is accepted only if its
QR pivot is significant at the scale of the whole clique, and a selection is
kept only if the chosen rows reproduce every row of the clique to relative
residual ``10^{-10}``; otherwise that clique falls back to the pivoted
choice. The residual is measured before the solve.

The table shows the five feeders of the small panel that use the chordal
path, in the base scenario, solved with Clarabel and the settings of the
how-to guide. The dual gap is the solver's dual objective against a local
solution. The pivoted rows are given once per feeder; their selection residual
is at most ``2\times10^{-15}`` and their largest coefficient is 1.0 on every
feeder.

| Feeder | Policy | Voltage share | Largest clique-map coefficient | Selection residual | Fallbacks | Status | Dual gap (%) |
|:--|:--|--:|--:|--:|--:|:--|--:|
| 22_4 | pivoted | 0.52 | 1.0 | ``1\times10^{-15}`` | – | `ALMOST_OPTIMAL` | 0.00025 |
| 22_4 | voltages first | 0.94 | ``1.9\times10^{5}`` | ``2.8\times10^{-11}`` | 0 | `NUMERICAL_ERROR` | 34 |
| 13_1 | pivoted | 0.51 | 1.0 | ``2\times10^{-15}`` | – | `ALMOST_OPTIMAL` | 0.0082 |
| 13_1 | voltages first | 0.81 | ``3.1\times10^{3}`` | ``3.2\times10^{-13}`` | 5 | `ALMOST_OPTIMAL` | 12 |
| 18_9 | pivoted | 0.54 | 1.0 | ``2\times10^{-15}`` | – | `ALMOST_OPTIMAL` | 0.0089 |
| 18_9 | voltages first | 0.88 | ``1.0\times10^{4}`` | ``1.5\times10^{-12}`` | 1 | `NUMERICAL_ERROR` | 9212 |
| 19_4 | pivoted | 0.60 | 1.0 | ``2\times10^{-15}`` | – | `ALMOST_OPTIMAL` | 0.0019 |
| 19_4 | voltages first | 0.93 | ``4.7\times10^{4}`` | ``3.0\times10^{-12}`` | 1 | `NUMERICAL_ERROR` | 376 |
| 3_2 | pivoted | 0.56 | 1.0 | ``2\times10^{-15}`` | – | `ALMOST_OPTIMAL` | 0.0027 |
| 3_2 | voltages first | 0.95 | ``1.8\times10^{4}`` | ``4.6\times10^{-12}`` | 0 | `ALMOST_OPTIMAL` | 1.9 |

With voltages preferred, the selected coordinates reproduce the cliques to
``3\times10^{-11}`` or better before the solve, and the clique maps contain
coefficients of ``10^3`` to ``10^5``. Clarabel then fails or returns a bound
of no use on all five feeders. The residual shows that the selection is
accurate in the norm used to check it. It does not bound the error that a
perturbation of that size causes in the optimal value of an ill-conditioned
SDP, so the experiment does not separate model-construction error from solver
error as causes of the gap. What it shows is that, with these coordinates,
Clarabel performs poorly on these feeders. The currents-first policy selects the same share of voltages as the
default and gives dual gaps within a factor of six of it, so the default
already keeps the currents. The experiment covers one solver, one scenario and
five feeders. Within that domain it is consistent with Gan and Low's
explanation, and it is the reason the package keeps `:pivoted` as the
default.

An earlier version of the preference policies estimated the rank of the
preferred rows at their own scale, which could discard a direction of the
clique; on 13_1 its selection residual was ``5.9\times10^{-7}``. The policies
above replace it.

The settings to use, and the steps on a network, are in the
[how-to guide](howto_ivrsdp_bound.md).

## 9. Evidence on low-voltage feeders

The numbers in this section were produced on 10 December 2026 from the code of
this page's commit by `examples/oa/run_ivrsdp_note_panel.sh` and
`examples/oa/multiplier_gap_panel.jl`; the table and Figure 3 are generated
from the results in `examples/results/ivrsdp_note_2026-12-10` by
`examples/oa/ivrsdp_note_figures.py`. The feeder data are not part of the
repository.

The cases are twelve reduced four-wire ENWL low-voltage feeders and two
snapshots (t500, t1000) of the 907-bus IEEE European low-voltage test feeder.
The objective is the active power imported at the source. In every scenario
the DER have a reactive capability of power factor 0.9. *DER ×2* doubles their
active-power capacity, *``i_{max}`` ×0.8* derates the line current limits, and
*load ×1.2* scales the loads. On the twelve ENWL feeders the preparation also
replaces the ``10^{10}`` S earthing shunt at the source neutral by a perfect
ground (`OA_EXACT_GROUNDS=1`, the panel default; the lvtestcase snapshots have
no such shunt), so these bounds refer to that slightly modified network; the
comparison with BMOPFTools below uses the unmodified one. The gap is
``(UB-LB)/|UB|`` in percent, with
``LB`` the safe bound after repair with Clarabel and ``UB`` the objective of a
local solution at tolerance ``10^{-10}``. The local solution is not verified
feasible (Section 7).

| Feeder | Buses | base | DER ×2 | DER ×2, ``i_{max}`` ×0.8 | load ×1.2 | Time, base (s) |
|:--|--:|--:|--:|--:|--:|--:|
| 23_3 | 5 | 2.8e-07 | 1e-07 | 1.9e-07 | 2.3e-07 | 0 |
| 9_4 | 24 | 9.8e-07 | 3.8e-07 | 4.5e-06 | 5.7e-05 | 5 |
| 5_6 | 36 | 6.1e-06 | 8.3e-08 | 7.8e-08 | 9.7e-06 | 4 |
| 18_6 | 45 | 5e-07 | 1.3e-07 | 1.5e-06 | 1.1e-05 | 12 |
| 22_4 | 54 | 0.00069 | 0.0003 | 1e-05 | 0.00078 | 1 |
| 13_1 | 77 | 0.0169 | 0.00054 | (a) | (a) | 1 |
| 18_9 | 96 | 0.0393 | 0.00047 | 0.00047 | 0.0064 | 4 |
| 19_4 | 110 | 0.0043 | 0.0010 | 0.0017 | 0.0036 | 2 |
| 3_2 | 140 | 0.0116 | 0.00044 | 8.7e-05 | 0.0068 | 3 |
| 13_4 | 178 | 0.0136 | 0.0105 | 0.0150 | 0.0651 | 36 |
| 2_4 | 241 | 0.0027 | 0.179 | 0.0092 | 0.0073 | 6 |
| 8_2 | 538 | 0.0870 | 0.408 | 0.347 | 0.182 | 86 |
| t1000 | 907 | 2.7e-05 | 2.7e-05 | 0.00014 | 3.1e-05 | 7 |
| t500 | 907 | 0.00038 | 0.00038 | 0.00033 | 0.00026 | 8 |

(a) no candidate: Ipopt `LOCALLY_INFEASIBLE`, Clarabel `INFEASIBLE`.

Times are build, solve and repair in the base scenario, measured while two
such runs shared the machine.

![For each feeder and scenario, the gap of the IVRSDP safe bound and of the multiplier bound on a logarithmic axis.](assets/ivrsdp_gaps.svg)

*Figure 3. Gap of the IVRSDP safe bound and of the multiplier bound
(`nlp_multiplier_lower_bound`, whose error terms are partly estimated) against
the same local solutions.*

Four observations follow.

- **The safe-bound gap is below 0.07 % in 49 of the 54 cases with a
  candidate** (48 are at most 0.065 %; 13_4 under load ×1.2 has 0.0651 %).
  The five others are 8_2 in every scenario (0.087 % to 0.41 %) and 2_4 under
  doubled generation (0.18 %).
- **The two bounds fail in different places.** The multiplier bound is below
  ``10^{-4}`` % in 50 of the 54 cases and costs seconds. In the other four,
  2_4 and 8_2 under doubled generation with and without derated lines, it is
  between 6 % and 62 %, and the IVRSDP safe bound is between 0.009 % and
  0.41 %. These are the cases in which the Lagrangian of the local solution
  has negative curvature along the circuit laws ([bracket](certificates.md)).
  Where the multiplier bound works it is the tighter and cheaper of the two.
- **Making the bound safe costs more than the solver's tolerance.** All
  chordal solves end with status `ALMOST_OPTIMAL`. On 8_2 with load ×1.2 the
  solver's dual objective gives a gap of 0.044 %, the safe bound 0.236 %
  before repair and 0.182 % after. On 13_4 with load ×1.2 the two are 0.0014 %
  and 0.065 %. The loss is the dual residual multiplied by the box (Section 6).
- **The repair solver matters.** The panel of 7 December 2026
  ([finding 41](oa_findings.md)) repaired with Mosek's linear programming
  solver and recorded smaller gaps on some cases, for example 0.096 % against
  0.182 % here on 8_2 with load ×1.2, and 0.0043 % against 0.039 % on 18_9 in
  the base scenario. Both are valid safe bounds; a better dual point gives a
  tighter one.

### Against BMOPFTools' IVR engine

The gaps above are measured against FormulationLab's exact model `IVRNLP`. To
check the bound against an independent implementation, we solved the same
cases with the OPF of BMOPFTools.jl, which builds its own current–voltage
model, at Ipopt tolerance ``10^{-10}``, and computed the IVRSDP safe bound on
the identical, unmodified networks (`OA_EXACT_GROUNDS=0`). The script is
`examples/oa/run_bmopf_engine_bound.sh`; the results are the `engine_*.json`
files next to the panel's.

| Scenario | Cases with a candidate | Safe bound below the engine's objective | Median gap (%) | Largest gap (%) | Largest difference engine vs `IVRNLP` (relative) |
|:--|--:|--:|--:|--:|--:|
| base | 14 | 14 | 0.0014 | 0.064 | ``1.5\times10^{-8}`` |
| DER ×2 | 14 | 14 | 0.00046 | 0.41 | ``1.2\times10^{-9}`` |
| DER ×2, ``i_{max}`` ×0.8 | 13 | 13 | 0.00033 | 0.33 | ``1.4\times10^{-9}`` |
| load ×1.2 | 13 | 13 | 0.0010 | 0.71 | ``1.2\times10^{-7}`` |

In all 54 cases with a candidate, the safe bound lies below the objective that
BMOPFTools finds, and the two exact models agree to ``1.2\times10^{-7}``
relative or better. On 13_1 in the two scenarios without a candidate,
BMOPFTools reports `LOCALLY_INFEASIBLE` and Clarabel reports the relaxation
`INFEASIBLE`. The largest gap, 0.71 % on 8_2 under load ×1.2, is larger than
the 0.18 % of the panel above on the network with an exact source ground. The
benchmark records only the safe bound, so we have not determined whether the
difference comes from the relaxation or from the step that makes it safe. The engine's
objectives are those of local solutions, so these are gaps to candidates, and
a bound below every candidate is consistent with, but does not prove, the
validity of the bound.

The outer approximation [IVROA](oa.md) gave a larger safe bound than IVRSDP on
13_4 in every scenario of the earlier panel; `safe_bound_portfolio` returns the
larger of the two. These results describe these feeders, scenarios and this
objective. They are gaps against a local solution of the exact four-wire
model, which has not been verified feasible, so they are gaps to a candidate,
not statements that the relaxation is exact.

## 10. Related work

The statements below about refs. 11 to 18, 25 to 31 come from the full texts.
Tables that the publishers typeset as images (in refs. 25 and 26) were not
read.

### The relaxation

Dall'Anese, Giannakis and Wollenberg (ref. 31) and Dall'Anese, Zhu and
Giannakis (ref. 13) lift the bus voltages of a three-phase network into one
matrix; these are among the first multiphase SDP relaxations. Gan and Low
(ref. 11) use one small block per line of a radial network, either of the
voltages at both ends (bus-injection) or of the sending voltage and the line
current (branch-flow), and prove that these two relaxations, as they specify
them, are equivalent. By the corollary of Section 3, `IVRSDP` has the value of
these relaxations on the networks they cover when its device constraints match
theirs and its strengthening rows are switched off; with them, its value is at
least theirs. Gan and Low also report the numerical difference between the two forms
that Section 8 examines: with voltage limits of ±10 %, the branch-flow form
returns rank-one blocks on the IEEE 13, 34, 37 and 123-bus feeders and on a
2,065-bus network, and the bus-injection form only on the 13 and 37-bus
feeders.

### Connections and devices

Zhao, Dall'Anese and Low (ref. 12) add delta connections to the branch-flow
form through a second block per bus, of the bus voltages and the delta
currents. In their results the line blocks have rank one to within
``10^{-6}`` and the delta blocks do not. Zhou et al. (ref. 15) trace this to
non-unique solutions: any positive semidefinite term can be added to the
current block. They prove that a rank-one voltage matrix suffices to recover a
solution, and give two recovery algorithms. Section 3 compares these separate
blocks with the joint lift. Liu et al. (ref. 18) and Wang and Yu (ref. 17) use
chordal decompositions of the voltage matrix for wye networks; Wang and Yu
add a rank-penalizing iteration. Bazrafshan, Gatsis and Zhu (ref. 16) relax
wye, closed-delta and open-delta voltage regulators in the branch-flow form.

### Neutral conductors

Refs. 11 to 18 work with three phase conductors; where the neutral is
mentioned, it has been removed by Kron reduction. Usman et al. keep the
neutrals as conductors, with grounding impedances and ZIP loads: first in one
bus-injection matrix (ref. 25), which ran out of memory on a 111-bus network,
then in branch-flow blocks per line, with delta loads (ref. 26). Their
constant-current load term is a Taylor approximation, so their model is not a
relaxation of the exact load law. Claeys, Geth and Deconinck (ref. 24)
formulate the exact four-wire problem in currents and voltages and show that
the power–voltage form admits spurious solutions in which a neutral voltage
is zero. Geth (ref. 27) shows the corresponding gap of the branch-flow
relaxation on a two-bus example and closes it with added equalities: the
device currents sum to zero, and Kirchhoff's law holds as a matrix equation
and not only on its diagonal. Section 3 works through that example. In our
reading, both equalities are products of a linear current law with the bus
voltages, so they are instances of ``AM=0`` and hold in `IVRSDP` by
Proposition 1.

### Exactness results

Zhou, Chen and Low (ref. 28) prove that the relaxation has a rank-one optimum
for radial multiphase networks of wye devices under five assumptions. The
central one is that critical buses are not adjacent, where a bus is critical
if it carries cost or has an injection limit that is active at the optimum.
The condition depends on the solution, and the authors call it restrictive.
Usman et al. (ref. 25) state that no sufficient condition is known for
networks with neutral conductors. We therefore report a gap, which is defined
whether or not the relaxation is exact.

### How results are judged

The works above judge a solution by the ratio of the two largest eigenvalues
of each block, by the power mismatch of a recovered point, or both. Three
compare with a nonlinear solver: Liu et al. report Ipopt within 0.06 % to
0.11 % of the SDP value on a 34-bus feeder, Usman et al. (ref. 26) and
Bazrafshan et al. use a gap threshold of 1 %. Usman et al. (ref. 25) report
that Ipopt and three other solvers failed on their four-wire nonlinear model,
so no gap was available.

### Bounds that survive floating point

Barzegar, Molzahn and Su (ref. 29) keep the multipliers of a local solution
where the dual matrix is already semidefinite and re-optimize the rest in a
reduced SDP. Qiu, Tanneau and Van Hentenryck (ref. 30) predict a dual point
with a neural network and repair it with an eigenvalue shift. Both rest on
weak duality at a dual point that is treated as feasible without error. None
of refs. 11 to 18 and 24 to 31 bounds the effect of a dual residual or of
rounding on the reported bound, as refs. 22 and 23 do for linear and
semidefinite programs in general. This is a statement about the works cited
here, not a claim of priority.

| Work | Lifted variables | Neutral | Delta | Blocks | Evidence reported |
|:--|:--|:--|:--|:--|:--|
| Dall'Anese et al. (refs. 13, 31) | bus voltages | Kron-reduced | no | one matrix; areas for distributed solution | rank of the solution |
| Gan and Low (ref. 11) | voltages, or voltage and current, per line | not mentioned | no | per line | eigenvalue ratio |
| Zhao et al. (ref. 12) | voltage and current per line; voltage and delta current per bus | not modeled | yes | per line and per bus | eigenvalue ratio; power flow check |
| Zhou et al. (ref. 15) | as ref. 12, also with one voltage matrix | not mentioned | yes | one matrix, or per line | eigenvalue ratio; power-balance violation |
| Liu et al. (ref. 18) | bus voltages | in phase matrices | no | per line (chordal) | rank; mismatch; Ipopt within 0.11 % |
| Wang and Yu (ref. 17) | bus voltages | not mentioned | no | chordal, by areas | rank; objective against nonlinear solvers |
| Bazrafshan et al. (ref. 16) | voltage and current per line | not mentioned | regulators | per line | gap below 1 % to a load flow |
| Usman et al. (ref. 25) | bus voltages, neutrals included | explicit | no | one matrix | eigenvalue ratio; mismatch |
| Usman et al. (ref. 26) | voltage and current per line, neutrals included | explicit | yes | per line | gap to Ipopt; mismatch |
| `IVRSDP` | reduced currents and voltages | explicit | yes | chordal, local elimination | safe-bound gap to a local solution |

## 11. How the claims are checked

- The examples of Sections 3 and 6 run when this page is built, with
  assertions on the two-wire case of ref. 27 (seven coordinates reduced to
  two, and the import 1.147226 pu from `IVRNLP`, `IVRSDP` and `BranchFlowSDP`),
  on the bounds 1, 2.25 and 2.5, on the agreement of the current–voltage and
  bus-injection forms, and on the validity of the safe bound for perturbed
  multipliers. The [how-to guide](howto_ivrsdp_bound.md)
  checks the package against a closed form on a two-wire service.
- The analytical suite in `test/sdp_tests.jl` covers two-bus circuits with
  known solutions, floating neutrals with mutual impedance, delta loads,
  generator capability and fixed transformers.
- The containment tests in `test/ac_validation_tests.jl` lift exact
  solutions into audited dense and chordal builds and check that every row
  holds ([AC containment](ac_validation.md)). `test/certificate_tests.jl`
  checks the safe bound of an `IVRSDP` solve against a feasible objective,
  and checks on a delta generator that the coil convention contains the exact
  model's point and the default does not (Section 4),
  and `test/oa_safe_bound_tests.jl` checks the safe-bound arithmetic on
  small conic models with known optima ([finding 40](oa_findings.md)).
- Section 9 compares the safe bound with the independent IVR model of
  BMOPFTools on 54 feeder cases, and Section 5 with a branch-flow relaxation
  on five.

These checks establish consistency on their cases. They do not prove the
unverified steps of Section 7.

## 12. Open problems

- **The remaining gap.** Under doubled generation, with and without derated
  lines, the gap on 2_4 and 8_2 is 0.009 % to 0.41 %, and almost all of it is
  the gap of the first-order relaxation: the solver's dual objective gives
  0.008 % to 0.39 %. On 8_2 in the base and load ×1.2 scenarios it is the
  other way round: the dual objective gives 0.014 % and 0.044 %, the safe
  bound 0.087 % and 0.18 %, so most of the gap is the cost of making the bound
  safe; on 13_1 and 18_9 a single-block solve shows that the relaxation itself
  is tight (Section 5). The two-bus
  experiment of Section 3 shows gaps of tens of percent under export against
  a binding voltage limit. Bound tightening, which shrinks the boxes used by
  the cuts and by the safe bound, and second-order moment blocks at a few
  buses are the candidates. Neither has been tested on four-wire networks.
  Options that already exist do not close it (see the sweep below).
- **The box.** The safe bound loses the residual times the box width. The
  magnitudes come from the triangle inequality and are loose for neutral
  voltages and currents.
- **Verification.** The unverified steps of Section 7 would need an interval
  enclosure of the null space and a checked mapping from the data.
- **Coordinates.** Section 8 tests one solver on five feeders. Whether a
  coordinate choice better than the pivoted default exists has not been
  examined.
- **Delta devices on feeders.** The experiment of Section 3 uses a two-bus
  network. The feeders of Section 9 have no delta devices, so the size of the
  gain on a feeder is not known.
- **Memory.** Assembly stores the electrical equations as a dense complex
  matrix of rows by coordinates before elimination, about 0.3 GB on 8_2, and
  peak memory there was 5.3 GiB, of which about 1.9 GiB is the Julia process
  itself. How much of the rest a sparse assembly and recovery would save has
  not been measured.
- **Nonlinear loads and controls.** Load envelopes add a relaxation that this
  note does not quantify, and tap positions are fixed.

### What the existing options change

Before new machinery, we asked whether options that already exist move these
gaps. The sweep solves IVRSDP on the five feeders of the Section 5 ablation,
in the base and DER ×2 scenarios, under nine settings. The settings are the
default, three clique-size caps, cost-based clique merging
(`clique_merge=:cost`), minimum-fill ordering
(`chordal_ordering=:minimum_fill`), both together, and line-voltage cuts
(`lnc=:lines`) with and without the last pair. The setup is that of Section 9:
Clarabel, LP dual repair, and gaps to the local IVRNLP objective of the panel.
Every one of the 90 solves ended `ALMOST_OPTIMAL`, so none of these options
fixes solve accuracy.

| Setting | Safe gap vs default (geometric mean) | Worst ratio | At least as good | Time vs default |
|:--|--:|--:|--:|--:|
| `clique_size=16` | 2.11 | 12.3 | 1 / 10 | 1.7 |
| `clique_size=24` | 1.33 | 7.3 | 6 / 10 | 1.1 |
| `clique_size=48` | 0.95 | 3.4 | 6 / 10 | 0.9 |
| `clique_merge=:cost` | 0.95 | 5.8 | 6 / 10 | 2.5 |
| `chordal_ordering=:minimum_fill` | 0.88 | 6.7 | 5 / 10 | 2.6 |
| minimum fill and cost merging | 0.55 | 2.0 | 6 / 10 | 3.1 |
| `lnc=:lines` | 2.64 | 15.7 | 0 / 10 | 1.2 |
| minimum fill, cost merging, `lnc=:lines` | 2.04 | 35.0 | 4 / 10 | 4.0 |

The table supports four observations.

- **Line-voltage cuts do not help.** They never gave a better safe bound. On
  the two DER ×2 cases with a real gap they leave the dual objective where it
  was, and the extra rows enlarge the dual residual that the safe bound pays
  for.
- **On 2_4 under DER ×2 the gap belongs to the relaxation.** All nine
  settings agree within 0.001 percentage points on primal objective, dual
  objective and safe bound (0.178 % to 0.184 %). Only a tighter relaxation
  can close it.
- **On 8_2 under DER ×2 the setting matters.** The safe gap is 0.408 % with
  the default, 0.362 % with `clique_size=24` and 0.363 % with minimum fill.
  Within each setting, primal and dual objectives agree within 0.01 points,
  yet they differ by 0.05 points between settings. Solve inaccuracy and the
  per-clique magnitude rows, which change with the cliques, could each cause
  this. We have not separated the two.
- **On the base scenarios ordering and merging matter most.** Minimum fill
  with cost merging cuts the safe gap on 8_2 from 0.087 % to 0.012 %, and on
  13_1 and 18_9 by a factor of about five. It does not help on 13_4 and 2_4,
  and it triples the time, mostly in the ordering. Smaller cliques are worse
  throughout, so merging is not too aggressive.

No setting wins on every case, so the default stays. Every safe bound is a
valid bound, so the larger of two bounds is also valid. Where the bound
matters, solving with the default and with minimum fill plus cost merging and
reporting the larger safe bound came within 0.001 points of the best value
of the sweep on 8 of the 10 cases. It missed by 0.02 points on 8_2 under
DER ×2 (0.382 % against 0.362 %) and by 0.001 points on 13_1 in the base
case. The option `consistency=:shared` is left
out: it assembles one reduced matrix entry by entry, which did not finish on
the smallest of these feeders.

The sweep is `examples/oa/ivrsdp_option_sweep.jl`, run by
`examples/oa/run_ivrsdp_option_sweep.sh`. Results are under
`examples/results/ivrsdp_note_2026-12-10/sweep/`.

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
    ["Optimal power flow in multiphase radial networks with delta connections"](https://www.osti.gov/biblio/1410967),
    *IREP Symposium*, 2017.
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
    ["Centralized OPF in unbalanced multi-phase neutral equipped distribution networks hosting ZIP loads"](https://doi.org/10.1109/ACCESS.2019.2958695),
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
30. G. Qiu, M. Tanneau and P. Van Hentenryck,
    ["Dual conic proxy for semidefinite relaxation of AC optimal power flow"](https://arxiv.org/abs/2502.06978),
    2025.
31. E. Dall'Anese, G. B. Giannakis and B. F. Wollenberg,
    ["Economic dispatch in unbalanced distribution networks via semidefinite relaxation"](https://arxiv.org/abs/1207.0048),
    2012.

For the component equations see the [IVR semidefinite relaxation](sdp.md);
for the numerical options, [SDP numerical profiles](sdp_numerics.md); for the
lineage of the other formulations, [literature and lineage](literature.md).
