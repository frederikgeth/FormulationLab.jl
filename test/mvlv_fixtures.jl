# Synthetic 11 kV / 400 V feeder: source, MV line, delta-wye transformer and a
# four-wire LV main with an earthed neutral. Buses
# between customers (`device_every`) carry no devices; `charging_S` is
# the line charging in S per metre at each line end. `earthing` is `:multiple`
# (neutral earthed at every `earth_every`-th bus), `:star` (at the transformer
# only) or `:isolated` (IT: not at all).
if !isdefined(@__MODULE__, :_mvlv_case)
function _mvlv_case(sections;load_w=1500.0,pv_w=2000.0,earth_S=0.1,section_m=40.0,device_every=1,earth_every=2,charging_S=0.0,earthing=:multiple)
    entries(prefix,M)=("$(prefix)_$(i)_$j"=>M[i,j] for i in axes(M,1) for j in axes(M,2))
    # ohm per metre, coupled overhead conductors
    R=[i==j ? 4.5e-4 : 5e-5 for i in 1:4,j in 1:4]
    X=[i==j ? 7.5e-4 : 7.5e-4-6e-5*log2(1+abs(i-j))-3.8e-4 for i in 1:4,j in 1:4]
    charging(n)=[i==j ? charging_S : -0.2charging_S for i in 1:n,j in 1:n]
    code(R,X,i)=(B=charging(size(R,1));Dict{String,Any}(entries("R_series",R)...,entries("X_series",X)...,
        entries("B_from",B)...,entries("B_to",B)...,entries("G_from",0B)...,entries("G_to",0B)...,"i_max"=>fill(i,size(R,1))))
    mv=["1","2","3"];lv=["1","2","3","n"];angles=[0.0,-2pi/3,2pi/3]
    bus(t,lo,hi)=Dict{String,Any}("terminal_names"=>t,"perfectly_grounded_terminals"=>String[],
        "vpn_min"=>fill(lo,3),"vpn_max"=>fill(hi,3))
    mvbus()=Dict{String,Any}("terminal_names"=>mv,"perfectly_grounded_terminals"=>String[],
        "v_min"=>fill(5700.0,3),"v_max"=>fill(7000.0,3))
    net=Dict{String,Any}("bus"=>Dict{String,Any}("src"=>mvbus(),"hv"=>mvbus()),
        "voltage_source"=>Dict("s"=>Dict{String,Any}("bus"=>"src","terminal_map"=>mv,
            "v_magnitude"=>fill(11e3/sqrt(3),3),"v_angle"=>angles,"cost"=>fill(0.25,3))),
        "linecode"=>Dict("mv"=>code(1e-3*R[1:3,1:3]./4.5e-4,1e-3*X[1:3,1:3]./7.5e-4,200.0),"lv"=>code(R,X,250.0)),
        "line"=>Dict{String,Any}("mv"=>Dict{String,Any}("bus_from"=>"src","bus_to"=>"hv","length"=>500.0,
            "linecode"=>"mv","terminal_map_from"=>mv,"terminal_map_to"=>mv)),
        "transformer"=>Dict("delta_wye"=>Dict("tx"=>Dict{String,Any}("bus_from"=>"hv","bus_to"=>"b0",
            "terminal_map_from"=>mv,"terminal_map_to"=>lv,"v_nom_from"=>11000.0,"v_nom_to"=>415.0,"tap"=>1.0,
            "s_rating"=>315e3,"r_series_from"=>0.0,"x_series_from"=>0.0,"r_series_to"=>0.0057,"x_series_to"=>0.0198))),
        "load"=>Dict{String,Any}(),"generator"=>Dict{String,Any}(),"shunt"=>Dict{String,Any}())
    for k in 0:sections
        net["bus"]["b$k"]=bus(lv,216.0,253.0)
        k==0 || (net["line"]["l$k"]=Dict{String,Any}("bus_from"=>"b$(k-1)","bus_to"=>"b$k","length"=>section_m,
            "linecode"=>"lv","terminal_map_from"=>lv,"terminal_map_to"=>lv))
        (earthing==:multiple ? k%earth_every==0 : earthing==:star && k==0) && (net["shunt"]["e$k"]=Dict{String,Any}("bus"=>"b$k","terminal_map"=>["n"],"G_1_1"=>earth_S,"B_1_1"=>0.0))
        (k==0 || k%device_every!=0) && continue
        j=k÷device_every;phase=string(mod1(j,3))
        net["load"]["d$k"]=Dict{String,Any}("bus"=>"b$k","terminal_map"=>[phase,"n"],"configuration"=>"SINGLE_PHASE",
            "model"=>"CONSTANT_POWER","v_nom"=>[230.0],"p_nom"=>[load_w],"q_nom"=>[0.2load_w])
        iseven(j) && (net["generator"]["pv$k"]=Dict{String,Any}("bus"=>"b$k","terminal_map"=>[phase,"n"],
            "configuration"=>"SINGLE_PHASE","p_min"=>[0.0],"p_max"=>[pv_w],"q_min"=>[-0.4pv_w],"q_max"=>[0.4pv_w],"cost"=>[0.1]))
    end
    net
end
end
