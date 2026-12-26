extends RefCounted

const TRIGGERS := ["point","entry","grasp","head","lock","brake","spring","hook","release","release_land","gem","checkpoint","wave","wave_both","restricted_both","colored_both","distance","land"]
const TITLES := ["到达会话点","进入关卡","成功牵手 / 拉住","踩头起跳","成功固定","高速空中固定","被弹簧弹起","成功挂绳","主动松绳","松绳后安全落地","收集水晶","共同激活检查点","奉献命中搭档","两人都奉献过","两人都经历技能限制","两人都踩过分色平台","距离板实际出现","安全落地"]

static func fresh(x: int,y: int) -> Dictionary:
	return {"kind":"chat","x":x,"y":y,"id":"chat_"+str(Time.get_ticks_usec()),"title":"新的会话","trigger":"point","scope":"near","radius":260,"who":-1,"once":true,"cooldown":20.0,"seconds":2.4,"lines":[{"speaker":0,"text":"等我一下。"},{"speaker":1,"text":"嗯，我在。"}]}

static func decode(raw: Dictionary) -> Dictionary:
	var id = raw.get("id","")
	var title = raw.get("title","会话")
	var trigger = raw.get("trigger","point")
	var scope = raw.get("scope","near")
	var radius = raw.get("radius",260)
	var who = raw.get("who",-1)
	var once = raw.get("once",true)
	var cooldown = raw.get("cooldown",20.0)
	var seconds = raw.get("seconds",2.4)
	var lines = raw.get("lines",[])
	if not id is String or not id.is_valid_ascii_identifier() or id.length()>64: return {}
	if not title is String or title.strip_edges().is_empty() or title.length()>32 or "\n" in title: return {}
	if trigger not in TRIGGERS or scope not in ["near","map"] or not once is bool: return {}
	if not radius is int and not radius is float: return {}
	if not is_finite(float(radius)) or radius!=floor(radius) or radius<16 or radius>4096: return {}
	if not who is int and not who is float: return {}
	if not is_finite(float(who)) or who!=floor(who) or int(who) not in [-1,0,1,2]: return {}
	for v in [cooldown,seconds]:
		if not (v is int or v is float) or not is_finite(float(v)): return {}
	if cooldown<3 or cooldown>600 or seconds<1 or seconds>8: return {}
	if not lines is Array or lines.is_empty() or lines.size()>12: return {}
	var cleaned := []
	for line in lines:
		if not line is Dictionary: return {}
		var speaker = line.get("speaker")
		var text = line.get("text")
		if not (speaker is int or speaker is float): return {}
		if not is_finite(float(speaker)) or speaker!=floor(speaker) or int(speaker) not in [0,1,2,3,4]: return {}
		if not text is String or text.strip_edges().is_empty() or text.length()>80 or "\n" in text: return {}
		cleaned.append({"speaker":int(speaker),"text":text.strip_edges()})
	return {"id":id,"title":title.strip_edges(),"trigger":trigger,"scope":"near" if trigger=="point" else "map" if trigger=="entry" else scope,"radius":int(radius),"who":int(who),"once":once,"cooldown":float(cooldown),"seconds":float(seconds),"lines":cleaned}
