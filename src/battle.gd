extends RefCounted

const N = 7
const SIZE = N*N
const SWORD = 0
const GUN = 1
const HEAL = 2
const RAGE = 3
const SU = 4
const POWER = 8
const LIFE = 1000
const STAGES = [
	["한산도 대첩", "와키자카 야스하루", "기습", "공격할 때 분노 15% 감소", 1750, 15.0, 220],
	["안골포 해전", "구키 요시타카", "철갑 방어", "백병전 피해 50% 감소", 2150, 14.0, 240],
	["정유재란", "토도 다카토라", "쇠사슬", "공격 후 2턴간 5칸 교환 봉쇄", 3170, 13.0, 285],
	["명량 해전", "구루시마 미치후사", "화공", "회복량 절반 · 화상 피해 36 포함", 3680, 12.0, 294],
	["노량 해전", "시마즈 요시히로", "결사 항전", "교대 방어 · 체력 절반부터 공격 강화", 4850, 9.0, 224],
]
var board := []
var locks := []
var stage := 0
var hp := LIFE
var enemy := 0
var rage := 0
var turns := 0
var interval:float
var remaining:float
var locked_until_turn := 0
var guard := -1
var moves := []
var stats := [0,0,0] # maximum chain, skill gems used, special volleys
var record := true
var events := []
var rng := RandomNumberGenerator.new()

func _init(level:int=0, seed_value:int=0):
	stage = level
	if seed_value: rng.seed = seed_value
	else: rng.randomize()
	interval = STAGES[level][5]
	remaining = interval
	enemy = STAGES[level][4]
	if level == 1 or level == 4: guard = SWORD
	for i in SIZE:
		var k = rng.randi_range(0,3)
		while (i%N >= 2 and board[i-1]==k and board[i-2]==k) or (i>=2*N and board[i-N]==k and board[i-N*2]==k):
			k = (k+1)%4
		board.append(k)
	refresh()

func state():
	return [hp,enemy,rage,turns]

func event(type:String, data:Dictionary={}):
	if record:
		data.type = type
		data.state = state()
		data.board = board.duplicate()
		events.append(data)

func adjacent(a:int,b:int):
	return abs(a-b)==N or (abs(a-b)==1 and a/N==b/N)

func exchange(a:int,b:int):
	var temp=board[a]
	board[a]=board[b]
	board[b]=temp

func run_length(i:int,d:int):
	var count=1
	for step in [-d,d]:
		var j=i+step
		while j>=0 and j<SIZE and (d==N or j/N==i/N) and (board[j]&7)==(board[i]&7):
			count+=1
			j+=step
	return count

func score_at(i:int):
	var x=run_length(i,1)
	var y=run_length(i,N)
	if x<3 and y<3:return 0
	var n = x+y-1 if min(x,y)>=3 else max(x,y)
	return n+int((board[i]&7)==SU)*20+int(board[i]>=POWER)*3

func refresh():
	moves=[]
	for i in SIZE:
		if i in locks:continue
		for d in [1,N]:
			var j=i+d
			if j>=SIZE or (d==1 and j%N==0) or j in locks or (board[i]&7)==(board[j]&7):continue
			exchange(i,j)
			var score=score_at(i)+score_at(j)
			exchange(i,j)
			if score:moves.append([i,j,score])
	if moves.is_empty():
		locks.clear()
		for i in range(SIZE-1,0,-1):exchange(i,rng.randi_range(0,i))
		while not matches().is_empty():
			for i in range(SIZE-1,0,-1):exchange(i,rng.randi_range(0,i))
		refresh()
		event("shuffle")

# Merge intersecting runs so a T or an L also counts as five.
func matches():
	var groups=[]
	for i in SIZE:
		var k=board[i]&7
		for d in [1,N]:
			if i>=d and (d==N or i%N>0) and (board[i-d]&7)==k:continue
			var j=i+d
			var run=[i]
			while j<SIZE and (d==N or j%N!=0) and (board[j]&7)==k:
				run.append(j)
				j+=d
			if run.size()<3:continue
			for idx in range(groups.size()-1,-1,-1):
				var g=groups[idx]
				for p in g:
					if p in run:
						for q in g:
							if q not in run:run.append(q)
						groups.remove_at(idx)
						break
			groups.append(run)
	return groups

func damage():
	var amount=STAGES[stage][6]
	if stage==4 and enemy*2<=STAGES[stage][4]:amount+=45
	return amount

# Exchanges resolve atomically. The attack clock runs independently of their animation.
func advance_time(seconds:float) -> int:
	if seconds<=0 or hp<=0 or enemy<=0:return 0
	remaining-=seconds
	var dealt=0
	while remaining<=0.000001 and hp>0:
		remaining+=interval
		var hit=damage()
		dealt+=hit
		hp=max(0,hp-hit)
		match stage:
			0:rage=max(0,rage-15)
			2:
				locks.clear()
				locked_until_turn=turns+2
				while locks.size()<5:
					var p=rng.randi_range(0,SIZE-1)
					if p not in locks:locks.append(p)
				if hp>0:refresh()
			4:guard=1-guard
	if dealt:
		# An older match snapshot must never undo a hit or restore drained rage.
		for pending in events:
			pending.state[0]=hp
			pending.state[2]=rage
	return dealt

func play(a:int,b:int):
	events=[]
	if min(a,b)<0 or max(a,b)>=SIZE or not adjacent(a,b) or a in locks or b in locks or hp<=0 or enemy<=0:return false
	exchange(a,b)
	event("swap",{"a":a,"b":b})
	var groups=matches()
	if not groups:
		exchange(a,b)
		event("miss",{"a":b,"b":a})
		return false
	turns+=1
	var chain=0
	while groups:
		chain+=1
		stats[0]=max(stats[0],chain)
		var clear=[]
		var spawn={}
		for g in groups:
			var before_enemy=enemy
			var kind=board[g[0]]&7
			var power=0
			for p in g:
				if board[p]>=POWER:power+=1
			stats[1]+=power
			clear.append_array(g)
			if g.size()>=4:
				var anchor=g[g.size()/2]
				if chain==1:
					if a in g:anchor=a
					if b in g:anchor=b
				spawn[anchor]=kind+POWER
				if g.size()>=5:
					spawn[g[0] if g[0]!=anchor else g[-1]]=SU
			var multiplier=(1.0+power*2)*(1.0+min(chain-1,6)*0.15)
			var amount=0
			var overflow=false
			if kind==RAGE:
				if rage==110:
					kind=SWORD
					overflow=true
				else:
					amount=min(110-rage,roundi(5*g.size()*multiplier))
					rage+=amount
			if kind==HEAL:
				amount=min(LIFE-hp,roundi((8 if stage==3 else 16)*g.size()*multiplier))
				hp+=amount
			elif kind==SWORD or kind==GUN:
				amount=roundi(20*g.size()*multiplier*(1+rage*0.01)*(0.5 if guard==kind else 1.0))
				enemy=max(0,enemy-amount)
			elif kind==SU:
				stats[2]+=1
				amount=roundi(150*g.size()*multiplier)
				hp=min(LIFE,hp+250)
				enemy=max(0,enemy-amount*3)
			event("match",{"cells":g,"kind":kind,"amount":amount,"power":power,"chain":chain,"overflow":overflow,"before_enemy":before_enemy})
		for p in clear:board[p]=spawn.get(p,-1)
		var falls={}
		for x in N:
			var dest=SIZE-N+x
			for p in range(dest,-1,-N):
				if board[p]>=0:
					board[dest]=board[p]
					if dest!=p:falls[dest]=(dest-p)/N
					dest-=N
			var distance=dest/N+1
			while dest>=0:
				board[dest]=rng.randi_range(0,3)
				falls[dest]=distance
				dest-=N
		event("drop",{"falls":falls,"spawn":spawn})
		if enemy<=0:return true
		var gather={}
		for target in [45,44,46]:
			if (board[target]&7)==SU:continue
			for i in SIZE:
				if (board[i]&7)==SU and i not in [44,45,46]:
					exchange(i,target)
					gather[target]=i
					gather[i]=target
					break
		if gather:event("gather",{"from":gather})
		groups=matches()
	if turns>=locked_until_turn:locks.clear()
	if hp>0:refresh()
	return true
