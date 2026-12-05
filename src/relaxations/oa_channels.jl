# Physical channels on which nonconvexity lives.
#
# A power channel is one coil/port with voltage u and current i (complex affine
# forms of the exact IVR state) whose product s = u conj(i) enters a nonconvex
# row. A voltage channel is a physical voltage map with a declared magnitude
# bound. Channels carry a reference frame: angles (θu, θi) used to rotate u and
# i before boxing them, so boxes stay thin in distribution networks where every
# phasor stays near its nominal angle.

struct _OAChannel
    label::String
    family::Symbol
    id::String
    k::Int
    ur::JuMP.AffExpr
    ui::JuMP.AffExpr
    ir::Union{Nothing,JuMP.AffExpr}
    ii::Union{Nothing,JuMP.AffExpr}
    s_nom::Union{Nothing,ComplexF64}
    s_box::Union{Nothing,NTuple{4,Float64}}
    vkey::Any
    θu::Float64
    θi::Float64
end
_oa_is_power(c::_OAChannel)=c.ir!==nothing

function _oa_eval(f::JuMP.AffExpr,value)
    s=f.constant
    for (v,c) in f.terms
        s+=c*(_oa_fixed(v) ? _oa_fixval(v) : value(v))
    end
    s
end
_oa_start(v)=something(JuMP.start_value(v),0.0)

"""Rotated real coordinates (Re, Im) of e^{-jθ}(a + j b)."""
_oa_rotate(a,b,θ)=(cos(θ)*a+sin(θ)*b, -sin(θ)*a+cos(θ)*b)
_oa_rotated_u(c::_OAChannel)=_oa_rotate(c.ur,c.ui,c.θu)
_oa_rotated_i(c::_OAChannel)=_oa_rotate(c.ir,c.ii,c.θi)

_oa_constant(f::JuMP.AffExpr)=isempty(_oa_free(f).terms)

function _oa_frame_angle(re,im,value;fallback=0.0)
    a=_oa_eval(re,value);b=_oa_eval(im,value)
    hypot(a,b)>1e-6 ? atan(b,a) : fallback
end

"""Collect voltage and power channels from an exact IVR build."""
function _oa_channels(build::IVRNLPBuild,options)
    e=build.electrical;z=build.state;model=build.model
    value=options.frames==:point ? (v->get(options.frame_point,_oa_key(v),_oa_start(v))) : _oa_start
    frame(re,im;fallback=0.0)=options.frames==:none ? 0.0 : _oa_frame_angle(re,im,value;fallback)
    channels=_OAChannel[];seen=Set{Any}()
    # Voltage channels: one per distinct declared magnitude map.
    for r in get(model.ext,:ivr_bus_limit_rows,Any[])
        key=_ivrn_row_key(r.row)
        key in seen && continue
        push!(seen,key)
        u=_linivr_eval(r.row,z);ur,ui=real(u),imag(u)
        (_oa_constant(ur) && _oa_constant(ui)) && continue
        push!(channels,_OAChannel("bus/$(r.b)/$(r.key)/$(r.channel)",:voltage,r.b,r.channel,ur,ui,
            nothing,nothing,nothing,nothing,key,frame(ur,ui),0.0))
    end
    devices=options.power_channels
    pairs=Set{Any}()
    for (family,id,v,i,d) in e.devices
        family in devices || continue
        count=length(v)
        pn=family==:load && !_sdp_is_impedance_load(d) ? e.values_for(d,"p_nom",count) : nothing
        qn=family==:load && !_sdp_is_impedance_load(d) ? e.values_for(d,"q_nom",count) : nothing
        constant_power=family==:load && lowercase(get(d,"model","constant_power"))=="constant_power"
        box=nothing
        if family in (:generator,:ibr)
            lo=(e.values_for(d,"p_min",count),e.values_for(d,"p_max",count),e.values_for(d,"q_min",count),e.values_for(d,"q_max",count))
            box=all(x->x!==nothing,lo) ? lo : nothing
        end
        for k in 1:count
            pair=(_ivrn_row_key(v[k]),_ivrn_row_key(i[k]))
            pair in pairs && continue
            push!(pairs,pair)
            u=_linivr_eval(v[k],z);c=_linivr_eval(i[k],z)
            ur,ui,ir,ii=real(u),imag(u),real(c),imag(c)
            # With a fixed voltage the power is affine in i, unless homogenized.
            (_oa_constant(ur) && _oa_constant(ui)) && !(options.homogenize && family==:voltage_source) && continue
            (_oa_constant(ir) && _oa_constant(ii)) && continue
            s=constant_power && pn!==nothing && qn!==nothing ? complex(pn[k],qn[k])/e.sb : nothing
            sb=box===nothing ? nothing : (box[1][k]/e.sb,box[2][k]/e.sb,box[3][k]/e.sb,box[4][k]/e.sb)
            θu=frame(ur,ui)
            sref=s!==nothing ? s : sb!==nothing ? complex((sb[1]+sb[2])/2,(sb[3]+sb[4])/2) : 0im
            θi=abs(sref)>1e-9 ? θu-angle(sref) : frame(ir,ii;fallback=θu)
            push!(channels,_OAChannel("$family/$id/$k",family,id,k,ur,ui,ir,ii,s,sb,pair[1],θu,θi))
        end
    end
    if :limits in devices
        for r in model.ext[:ivr_lifting].records
            r.kind==:power || continue
            _,vk,ik=r.key;pair=(vk,ik)
            pair in pairs && continue
            push!(pairs,pair)
            u=_linivr_eval(Dict(vk),z);c=_linivr_eval(Dict(ik),z)
            ur,ui,ir,ii=real(u),imag(u),real(c),imag(c)
            (_oa_constant(ur) && _oa_constant(ui)) && continue
            (_oa_constant(ir) && _oa_constant(ii)) && continue
            θu=frame(ur,ui)
            push!(channels,_OAChannel("limit/$(hash(pair))",:limit,"",0,ur,ui,ir,ii,nothing,nothing,vk,θu,frame(ir,ii;fallback=θu)))
        end
    end
    channels
end
