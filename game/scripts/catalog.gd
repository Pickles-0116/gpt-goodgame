extends RefCounted

const WEAPONS = {
	"pistol": {"name":"M9 手枪", "price":180, "damage":24.0, "mag":12, "rate":0.28, "reload":1.35, "ammo":"9mm", "range":27.0, "spread":0.012, "color":"#e4bf79"},
	"smg": {"name":"MP5 冲锋枪", "price":650, "damage":12.0, "mag":30, "rate":0.12, "reload":1.8, "ammo":"9mm", "range":24.0, "spread":0.06, "color":"#83c8ba"},
	"shotgun": {"name":"泵动霰弹枪", "price":950, "damage":10.0, "mag":6, "rate":0.85, "reload":2.1, "ammo":"shell", "range":17.0, "spread":0.15, "color":"#d78661"},
	"rifle": {"name":"巡逻步枪", "price":1200, "damage":30.0, "mag":24, "rate":0.23, "reload":2.0, "ammo":"rifle", "range":35.0, "spread":0.018, "color":"#9cc78c"}
}
const SUPPLIES = {
	"ammo9": {"name":"9mm 弹药 ×60", "price":60, "ammo":"9mm", "amount":60},
	"ammo_rifle": {"name":"步枪弹药 ×60", "price":90, "ammo":"rifle", "amount":60},
	"ammo_shell": {"name":"霰弹 ×12", "price":60, "ammo":"shell", "amount":12},
	"medkit": {"name":"医疗包", "price":60, "amount":1}
}
const BUILDINGS = {
	"bench": {"name":"制作工作台", "price":100, "wood":10, "metal":0, "hp":300.0, "size":Vector2(3,3), "desc":"靠近按 E 升级制作台，制作手雷、爆破陷阱、弹药与巡逻机器人"},
	"aid": {"name":"营地急救台", "price":80, "wood":6, "metal":0, "cloth":2, "hp":250.0, "size":Vector2(3,3), "desc":"现场护理及医疗站升级，无需用电"},
	"clinic": {"name":"医疗站", "price":200, "wood":0, "metal":8, "medical":4, "hp":400.0, "size":Vector2(3,3), "desc":"在急救台升级，可处理中毒与感染"},
	"cook": {"name":"炊事台", "price":100, "wood":8, "metal":3, "hp":250.0, "size":Vector2(3,3), "desc":"将库存食水做成可随身携带的熟食"},
	"wall": {"name":"木制围墙", "price":40, "wood":5, "metal":0, "hp":300.0, "size":Vector2(2,2), "desc":"阻挡僵尸，提供一个自动机枪挂点"},
	"gate": {"name":"据点木门", "price":80, "wood":10, "metal":0, "hp":400.0, "size":Vector2(4,2), "desc":"按 E 开关，打开后双方均可通过"},
	"tent": {"name":"应急宿营帐篷", "price":80, "wood":8, "metal":0, "hp":180.0, "size":Vector2(3,3), "beds":2, "desc":"床位 +2 · 无需居民操作；先扩床位再救人"},
	"house": {"name":"幸存者住所", "price":180, "wood":20, "metal":0, "hp":400.0, "size":Vector2(5,5), "desc":"居民床位 +4"},
	"farm": {"name":"种植农田", "price":200, "wood":20, "metal":0, "hp":300.0, "size":Vector2(5,5), "desc":"分配普通居民，每人每天最多产出4食物"},
	"water": {"name":"净水工作站", "price":220, "wood":15, "metal":5, "hp":350.0, "size":Vector2(5,5), "desc":"分配普通居民，每人每天最多产出4淡水"},
	"repair": {"name":"自动维修站", "price":120, "wood":10, "metal":0, "hp":300.0, "size":Vector2(3,3), "desc":"空闲时自动修补安全区内的围墙与城门；每4秒最多75点，消耗10金币和1木材"},
	"lumber": {"name":"伐木棚", "price":220, "wood":16, "metal":4, "hp":260.0, "size":Vector2(3,3), "desc":"营地一级后解锁；2个岗位，每位在岗居民每天产出5木材，不产食物或淡水"}
}
const CAMP_LEVELS = [
	{"name":"初始营地", "half":17.0, "price":0, "wood":0, "metal":0},
	{"name":"一级营地", "half":23.0, "price":150, "wood":12, "metal":0},
	{"name":"二级营地", "half":30.0, "price":400, "wood":25, "metal":8}
]
const METAL_SELL_PRICE = 4
const WOOD_PACK = {"amount":10, "price":80, "daily":2}
const REPAIRKIT = {"price":80, "daily":2}
const STACK = {"food":6, "water":6, "wood":10, "metal":5, "trap":2, "foam":2, "repairkit":2, "robot":1, "cloth":10, "rubber":10, "tendon":5, "bone":5, "medical":5}
const RES_NAMES = {"food":"食物", "water":"淡水", "wood":"木材", "metal":"废金属", "grenade":"手雷", "trap":"爆破陷阱", "foam":"缠绕陷阱", "repairkit":"加固包", "medkit":"医疗包", "ammo9":"9mm子弹", "ammo_rifle":"步枪子弹", "ammo_shell":"霰弹", "cloth":"布料", "rubber":"橡胶", "tendon":"跑者韧腱", "bone":"破墙者骨甲片", "medical":"医疗辅料", "plate":"复合护板", "bandage":"绷带", "hemostat":"止血包", "cleanser":"消毒用品", "painkiller":"止痛药", "antibiotic":"抑菌药", "antidote":"解毒剂", "meal":"熟食餐", "flare":"信号棒", "robot":"防守巡逻机器人"}
const LOGISTICS = {
	"bandage":{"price":15,"detail":"3秒包扎，止轻出血并回复15生命"},
	"hemostat":{"price":25,"detail":"2秒稳定重出血"},
	"cleanser":{"price":20,"detail":"清除伤口污染，预防感染"},
	"medkit":{"price":60,"detail":"回复50生命并止轻出血"},
	"painkiller":{"price":25,"detail":"60秒内缓解疼痛"},
	"antibiotic":{"price":45,"detail":"暂时抑制感染，回医疗站完成治疗"},
	"antidote":{"price":35,"detail":"降低体内毒量，离开毒区后使用"},
	"flare":{"price":20,"detail":"投向鼠标位置，照亮附近20秒"},
	"food":{"price":30,"detail":"应急口粮送至营地仓库"},
	"water":{"price":20,"detail":"安全淡水送至营地仓库"}
}
const RECIPES = {
	"grenade":{"cost":{"metal":3,"cloth":2,"rubber":1},"amount":1,"seconds":18.0,"bench_level":1,"station":"bench","detail":"投掷后约1.5秒爆炸，中心/边缘约100/40。"},
	"trap":{"cost":{"metal":4,"rubber":2,"cloth":1},"amount":1,"seconds":20.0,"bench_level":1,"station":"bench","detail":"白天预埋，敌人靠近触发约180/80爆炸；未触发可收回。"},
	"ammo9":{"cost":{"metal":2,"cloth":1,"rubber":1},"amount":24,"seconds":18.0,"bench_level":2,"station":"bench","ammo":"9mm","detail":"24发9mm，可送到随身或公共仓库。"},
	"ammo_rifle":{"cost":{"metal":4,"rubber":2,"cloth":1},"amount":18,"seconds":24.0,"bench_level":2,"station":"bench","ammo":"rifle","detail":"18发步枪弹，可送到随身或公共仓库。"},
	"ammo_shell":{"cost":{"metal":5,"rubber":2,"cloth":2},"amount":6,"seconds":26.0,"bench_level":2,"station":"bench","ammo":"shell","detail":"6发霰弹，可送到随身或公共仓库。"},
	"robot":{"cost":{"metal":8,"rubber":4,"cloth":2,"tendon":1,"bone":1},"amount":1,"seconds":35.0,"bench_level":3,"station":"bench","detail":"一次性巡逻机器人：50生命；按机枪手方式使用公共仓库9mm，阵亡原地范围爆炸。"},
	"meal":{"cost":{"food":2,"water":1,"wood":1},"amount":2,"seconds":8.0,"station":"cook","detail":"恢复体力，并抵扣主角今日一份口粮。"}
}
const BENCH_RECIPES = ["grenade","trap","ammo9","ammo_rifle","ammo_shell","robot"]
const BENCH_UPGRADES = {
	2: {"gold":160,"wood":12,"metal":6,"cloth":2},
	3: {"gold":280,"wood":20,"metal":10,"tendon":2}
}
const ENEMIES = {
	"walker": {"name":"游荡感染者", "hp":60.0, "speed":1.7, "damage":10.0, "wall_damage":12.0, "reward":15, "color":"#8d9b69"},
	"runner": {"name":"奔跑感染者", "hp":48.0, "speed":3.3, "damage":8.0, "wall_damage":8.0, "reward":20, "color":"#c09866"},
	"brute": {"name":"破墙者", "hp":300.0, "speed":1.1, "damage":25.0, "wall_damage":60.0, "reward":80, "color":"#b76d57"},
	"armored": {"name":"护甲感染者", "hp":480.0, "speed":1.2, "damage":25.0, "wall_damage":45.0, "reward":100, "color":"#657a72", "interval":1.5, "front_armor":0.35},
	"cyst": {"name":"囊肿感染者", "hp":120.0, "speed":1.5, "damage":10.0, "wall_damage":30.0, "reward":45, "color":"#9aad62", "interval":4.5, "ranged":true, "range":10.0}
}

static func weapon_damage(id: String, level: int) -> float:
	return float(WEAPONS[id].damage) * (1.0 + 0.25 * (level - 1))
