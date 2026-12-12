# Diagnostic only: mutate a privately built BMOPFTools model, never its source
# network or checkout.
#
# Since BMOPFTools 602992e29 (#490) a generator whose static q_min equals q_max
# is stamped natively as one `:generator_q_equality` row. That native row is now
# the reference for the exact equality representation. The original zero-width
# pair of inequalities, which earlier reference revisions stamped, is retained as
# the control by splitting each native equality back into a pair.

"Number of native fixed-Q equality rows in a built reference model."
_native_fixed_q_equalities(ctx)=count(k->k.family==:generator_q_equality,
    BMOPFTools.opf_object_keys(ctx;kind=:constraint))

"Reference keys of the Q-limit rows the diagnostic multiplier summaries read."
const _FIXED_Q_FAMILIES=(:generator_q_lower,:generator_q_upper,:generator_q_equality,
    :diagnostic_generator_q_lower,:diagnostic_generator_q_upper)

"""
Replace each native `:generator_q_equality` row by the zero-width pair
`f >= q, f <= q` and return the number of rows split. The pair is registered
under `:diagnostic_generator_q_lower/_upper`, so it is never mistaken for the
reference's own rows. Ranged limits and parameter-bound rows are left alone.
"""
function _fixed_q_pairs!(ctx)
    split=0
    for key in collect(BMOPFTools.opf_object_keys(ctx;kind=:constraint))
        key.family==:generator_q_equality || continue
        # This experiment supports static constraints only. Do not invalidate a
        # parameter binding or pretend the pair retains the equality dual.
        haskey(ctx.parameter_bindings,key) &&
            error("Diagnostic fixed-Q hook does not support parameter-bound limits")
        ref=BMOPFTools.opf_object(ctx,key);c=JuMP.constraint_object(ref)
        c.set isa JuMP.MOI.EqualTo || error("Native fixed-Q row is not an equality")
        q=c.set.value
        lo=JuMP.add_constraint(ctx.model,JuMP.ScalarConstraint(c.func,JuMP.MOI.GreaterThan(q)))
        hi=JuMP.add_constraint(ctx.model,JuMP.ScalarConstraint(c.func,JuMP.MOI.LessThan(q)))
        JuMP.delete(ctx.model,ref)
        # Registry removal currently needs the context dictionary; this hook is
        # version-pinned integration infrastructure, not a public compiler API.
        delete!(ctx.objects,key)
        BMOPFTools.register_opf_constraint!(ctx,:diagnostic_generator_q_lower,key.index,lo)
        BMOPFTools.register_opf_constraint!(ctx,:diagnostic_generator_q_upper,key.index,hi)
        split+=1
    end
    split
end
