class_name NPCManager
extends Node3D

const ARCHETYPES := [
	{"id": "brick_mason", "label": "Mud-Brick Mason", "roughness": 0.92, "metallic": 0.0, "pool": 10},
	{"id": "water_carrier", "label": "Water Carrier", "roughness": 0.92, "metallic": 0.0, "pool": 6},
	{"id": "foreman", "label": "Foreman / Merchant", "roughness": 0.92, "metallic": 0.0, "pool": 6},
	{"id": "royal_scribe", "label": "Royal Scribe", "roughness": 0.92, "metallic": 0.0, "pool": 5},
	{"id": "temple_priest", "label": "Temple Priest", "roughness": 0.92, "metallic": 0.0, "pool": 5},
	{"id": "bronze_guard", "label": "Bronze Sentry", "roughness": 0.62, "metallic": 0.35, "pool": 4},
]

const RIG_BIND_DIST := 50.0
const RIG_RELEASE_DIST := 60.0
const EVICT_MARGIN := 5.0

# Exact Grand Babylonian Market Plaza vendor positions (plaza top y = 0.20, 0.45m behind each solid counter)
const MARKET_VENDORS := [
	{"vendor_id": "vendor_spice", "arch": "foreman", "name": "Nabu-shum", "role": "Spice Merchant", "x": -14.45, "y": 0.20, "z": 58.0, "yaw": 1.5708, "scale": 1.03},
	{"vendor_id": "vendor_pottery", "arch": "brick_mason", "name": "Bel-uballit", "role": "Pottery Seller", "x": -14.45, "y": 0.20, "z": 63.5, "yaw": 1.5708, "scale": 1.02},
	{"vendor_id": "vendor_carpet", "arch": "water_carrier", "name": "Shamash-ilai", "role": "Carpet Weaver", "x": -14.45, "y": 0.20, "z": 69.0, "yaw": 1.5708, "scale": 1.02},
	{"vendor_id": "vendor_bronze", "arch": "bronze_guard", "name": "Sin-iddinam", "role": "Bronze Smith", "x": -14.45, "y": 0.20, "z": 74.5, "yaw": 1.5708, "scale": 1.04},
	{"vendor_id": "vendor_date", "arch": "water_carrier", "name": "Ishtar-reminni", "role": "Date & Grain Vendor", "x": 14.45, "y": 0.20, "z": 58.0, "yaw": -1.5708, "scale": 1.01},
	{"vendor_id": "vendor_scribe", "arch": "royal_scribe", "name": "Marduk-nasir", "role": "Scribe & Tablet Trader", "x": 14.45, "y": 0.20, "z": 63.5, "yaw": -1.5708, "scale": 1.02},
	{"vendor_id": "vendor_carpet", "arch": "water_carrier", "name": "Tashmetu-banat", "role": "Silk & Linen Merchant", "x": 14.45, "y": 0.20, "z": 69.0, "yaw": -1.5708, "scale": 1.01},
	{"vendor_id": "", "arch": "temple_priest", "name": "Kudurru-shum", "role": "Incense & Oil Seller", "x": 14.45, "y": 0.20, "z": 74.5, "yaw": -1.5708, "scale": 1.02},
	{"vendor_id": "vendor_date", "arch": "brick_mason", "name": "Nidin-Bel", "role": "Bread & Grain Baker", "x": -7.8, "y": 0.20, "z": 56.05, "yaw": 0.0, "scale": 1.02},
	{"vendor_id": "", "arch": "foreman", "name": "Rim-Sin", "role": "Wine & Olive Oil Trader", "x": 7.8, "y": 0.20, "z": 56.05, "yaw": 0.0, "scale": 1.03},
	{"vendor_id": "", "arch": "royal_scribe", "name": "Arad-Gula", "role": "Gem & Amulet Trader", "x": -7.8, "y": 0.20, "z": 75.95, "yaw": 3.1416, "scale": 1.01},
	{"vendor_id": "", "arch": "water_carrier", "name": "Shulgi-bani", "role": "Basket & Reed Weaver", "x": 7.8, "y": 0.20, "z": 75.95, "yaw": 3.1416, "scale": 1.01},
]

const VENDOR_DIALOGUES := {
	"vendor_spice": {
		"early": [
			"Saffron from the eastern hills, myrrh from southern caravans, and bitter cumin ground fresh at dawn!",
			"Every mason climbing the new foundations buys dried ginger for the wind. Take a pinch—smell the sun!",
			"They say the King's brickyard runs day and night now. Good for trade, heavy on the throat!",
		],
		"mid": [
			"The dust from those high tiers blows all the way down the bazaar! Good thing my spice jars have wax seals.",
			"Half the city's silver passes my stall before sunrise. Even foremen need cardamom to keep their voices sharp!",
			"Care to trade for crushed lapis dust? No? Then smell this cedar resin—it steadies nerves on the Spiral Ramp.",
		],
		"late": [
			"My incense sticks lean toward the Tower without any breeze. Have you felt how thin the air tastes?",
			"Merchants whisper the upper stones brush the clouds now. Who buys pepper when the heavens open?",
			"Take a packet of juniper berries for luck. If you climb to the top, offer a prayer for humble traders.",
		],
		"complete": [
			"By Marduk's beard! Look above the clouds—a city of pure gold, shining brighter than polished brass!",
			"I closed my saffron chests just to stare upward. No caravan from Dilmun ever brought a sight like that.",
			"They say the Golden Stairway waits at the summit. Tread softly, traveler—some spices are too fierce to burn.",
		],
		"smiting": [
			"My jars! My saffron bowls! The very heavens are splitting open above the bazaar!",
			"Run away from the plaza! Lightning tore right through the clouds—Marduk have mercy on us!",
			"Forget the silver—grab the children and head for the river reeds!",
		],
	},
	"vendor_carpet": {
		"early": [
			"Fine Babylonian wool, dyed in crushed murex and Ishtar lapis blue! Every knot tied by hand.",
			"The temple priests ordered twelve crimson runners for the Grand Atrium. My loom hasn't rested in weeks!",
			"Sit, feel the weave—soft as river moss, sturdy enough to outlast three floods of the Euphrates.",
		],
		"mid": [
			"Look at this border pattern: seven rising terraces for the seven tiers of our great Ziggurat!",
			"The wind from the river carries baked-clay scent onto my drying yarns. Gives every rug the mark of Babylon.",
			"A carpenter begged me for a thick felt mat to sleep beneath the ramp. Half the city barely goes home now.",
		],
		"late": [
			"I wove a sky-blue tapestry last night, and by morning the Tower itself had climbed right into that color.",
			"Every merchant in this market pauses between sales to squint upward. Can you really hear singing above?",
			"Would you carry a small woven ribbon to the summit? I'd like one thread of Babylon to touch the sky.",
		],
		"complete": [
			"Look at the luster on that Golden Stairway—no silk loom in Shinar could imitate radiance like that!",
			"My finest lapis carpet looks like faded mud beside the blue gates shining beyond those clouds.",
			"Stand back and marvel with me, friend. The weavers will sing of this day for a thousand harvests.",
		],
		"smiting": [
			"Drop the bolts of cloth! The sky just turned the color of a kiln furnace!",
			"My looms are shaking off the ground! Get under the brick arches—now!",
			"We wove our pride too tall! Oh heavens, spare the city!",
		],
	},
	"vendor_pottery": {
		"early": [
			"Freshly turned amphorae, sun-dried and double-fired in the western kilns! Zero cracks, guaranteed.",
			"Water carriers come through here twenty times a shift. Without good clay jugs, the brickyards would stop dead.",
			"Glazed blue rim or plain buff clay? Both stay cool even when the desert wind roars past noon.",
		],
		"mid": [
			"Our kiln masters doubled their firing loads to keep pace with the brick masons up on the Tower.",
			"My shelf rattles faintly every time a crane drops a sandstone lintel! Makes a potter nervous.",
			"Need a sturdy oil lamp? The stairwells inside the Grand Atrium burn through hundreds every night.",
		],
		"late": [
			"Even the clay in my water wheel trembles when the wind whips off those upper tiers.",
			"Old potters say clay should stay near the earth where it was dug. Reaching into heaven makes it brittle.",
			"Take care on those high parapets, traveler. I wouldn't want to drop a jar—or a friend—from up there.",
		],
		"complete": [
			"Look at the cloudlight glinting off my glazed bowls! The whole bazaar glows like temple gold!",
			"I never imagined my humble clay jars would sit beneath the very threshold of the Kingdom of Heaven.",
			"All morning nobody broke a single vessel. The whole city is holding its breath in wonder.",
		],
		"smiting": [
			"The shelves! Every amphora is shattering! Run before the awning poles snap!",
			"Fire from the sky! Fire straight down the core of the Tower!",
			"Down! Get down! Stones are raining from the upper ramp!",
		],
	},
	"vendor_scribe": {
		"early": [
			"Fresh river clay tablets, bronze styluses, and cedar seal cylinders—every deed properly witnessed!",
			"The King demands daily tallies of bitumen, reeds, and kiln-baked brick. My reeds are worn to splinters.",
			"Would you care for a pocket map of the Grand Atrium? One grain of silver—saves an hour of wandering.",
		],
		"mid": [
			"Already four hundred thousand bricks recorded this season, and the masons say they're only half finished!",
			"Funny thing—three laborers spoke an unfamiliar cadence yesterday. Chalk it up to exhaustion, I suppose.",
			"I copy the names of every master builder onto lasting clay. Centuries from now, they'll still read of us.",
		],
		"late": [
			"My stylus slipped twice while writing today's elevation mark. The Tower rises higher than our old star charts!",
			"Ancient hymns warned that mortal stone should never scrape the dwelling of the Most High.",
			"When the clouds part above the summit, remember my stall—tell me the shape of the script upon that Gate!",
		],
		"complete": [
			"Quickly, hand me wet clay! I must record every ray of light pouring off that Golden Stairway!",
			"No astronomer of Babylon ever drew a wonder like this. The Kingdom of Heaven rests upon our horizon!",
			"History bends today, traveler. Be careful what you step through at the top of those stairs.",
		],
		"smiting": [
			"The clay tablets are cracking across the ledger! Thunder deafens the whole courtyard!",
			"My words—I can't even read my own cuneiform! What has happened to our tongues?!",
			"Flee the market! The heavens themselves are unmaking the Tower!",
		],
	},
	"vendor_date": {
		"early": [
			"Sweet Euphrates dates, roasted barley cakes, and cool fig syrup straight from the oasis palms!",
			"A mason can't lay three hundred bricks on an empty stomach. Grab a handful of honeyed dates!",
			"Hear the palms rustling beside the well? Even on hot afternoons, our oasis keeps the market green.",
		],
		"mid": [
			"Grain barges unload at the river jetties twice a day just to feed the ramp crews!",
			"Try the spiced flatbread—baked on river stone, warm as the afternoon sun.",
			"My baskets empty faster than the date palms can ripen. Babylon grows hungrier as it climbs higher.",
		],
		"late": [
			"Even the birds left the palm crowns an hour ago. They keep circling far above the rising ramp.",
			"Take extra water from the stone well if you're bound for the summit. It's a long climb back down.",
			"The elders sit quiet over their bowls tonight. Everyone feels something grand—or terrible—drawing near.",
		],
		"complete": [
			"Praise be—look at those clouds shimmering like combed golden wheat above the palms!",
			"My grandmother swore the sky had gates of light. I never thought I'd sell dates right beneath them.",
			"Come share a handful of figs to celebrate! Today the oasis and the heavens meet.",
		],
		"smiting": [
			"Leave the grain sacks! Get away from the palm trees—lightning strikes the tall crowns!",
			"The river well is rippling with thunder! Run toward the southern ridge!",
			"Heavens above, forgive our city! The sky is tearing itself apart!",
		],
	},
	"vendor_bronze": {
		"early": [
			"Hammered bronze chisels, brass oil lanterns, and sturdy plumb bobs for straight tower walls!",
			"Every gate sentry wears breastplates forged right on this anvil. Solid tin-copper alloy, never brittle.",
			"Need a sharp trowel or a mason's mallet? Honest weight, tested against the royal stone.",
		],
		"mid": [
			"Hear that ringing chime? That's copper bracing being riveted into the upper timber cranes.",
			"Half the city's bronze goes straight to crane pulleys and gate hinges now. My furnace stays roaring!",
			"Keep your blade tucked in the bazaar, friend. Sentries watch both the market plaza and the South Gate.",
		],
		"late": [
			"My iron-tipped chisels buzzed like bees when the last crane reached the high rim. Oddest thing.",
			"Look how the brass lanterns flare toward the cloud deck. Something immense waits above that stone.",
			"If you mean to walk the upper ramp, test every parapet brace—winds up there bend stout timber.",
		],
		"complete": [
			"Even my brightest burnished bronze looks dull next to the fire on that Golden Stairway!",
			"In forty years at the forge, I never hammered gold that shone like the Kingdom of Heaven above us.",
			"I won't swing my hammer today. Some works belong to gods alone.",
		],
		"smiting": [
			"My brazier! Sparks everywhere—shield your eyes from the flash!",
			"Brace against the stonework! The very bones of the Tower are breaking in two!",
			"Fall back to the open plain! Not even forged bronze can stop wrath from the sky!",
		],
	},
}

const ARCH_DIALOGUES := {
	"brick_mason": {
		"early": [
			"Sun-baked mud brick and river bitumen—stronger than quarried rock when laid true!",
			"My back aches from hauling courses since dawn, yet look how straight those lower walls stand.",
			"Mind the wet mortar along the inner piers. One boot print and the foreman sends me back to redo it!",
		],
		"mid": [
			"Three turns up the Spiral Ramp and the river looks like a ribbon of silver!",
			"Every block we hoist passes twelve pairs of hands before it rests on the rising rim.",
			"Keep your eyes on the footing near the gallery curves—winds whip right through the arches up high.",
		],
		"late": [
			"We've laid the last high cornice under pale clouds. Never built anything this close to the stars.",
			"Even the stoutest mason speaks in a whisper up here. The air hums like a harp string.",
			"They say when the summit cap settles, a stairway of gold will appear. Think they're joking?",
		],
		"complete": [
			"By my plumb line—we actually finished it! And look at what hangs radiant above our stonework!",
			"I've got clay on my sleeves and heaven right above my helmet. Worth every blistered palm.",
			"Wait—don't rush blindly through that upper Gate. Some thresholds aren't meant for dusty boots.",
		],
		"smiting": [
			"The courses are shearing loose! Drop the trowels and run down the stairs!",
			"Oh Marduk, the keystone just cracked! The whole rim is falling!",
			"Get off the ramp! Down to the sand before the parapets give way!",
		],
	},
	"water_carrier": {
		"early": [
			"Cold water from the Euphrates well! Keeps the mortar slick and the masons on their feet.",
			"Two heavy jars up the steps, empty jars down—my calves could outrun a chariot by now.",
			"The oasis palms around the market plaza give the only cool shade between here and the kilns.",
		],
		"mid": [
			"Up past the second gallery, the breeze dries sweat before it even hits my tunic.",
			"Need a sip? Plenty more drawn fresh from the stone well by the bazaar stalls.",
			"Even the cranes' timber axles get splashed down when the desert glare gets fierce.",
		],
		"late": [
			"My water barely sloshes anymore—everyone just stands staring straight up at the clouds.",
			"It's colder up near the summit than by the river before sunrise. Watch your step on the dew!",
			"I'll finish this last run to the parapet, then I'm watching the unveiling from the courtyard.",
		],
		"complete": [
			"Look at the sky reflecting in my water jar—pure gleaming gold! Not a single cloud of dust!",
			"All those trips up the Spiral Ramp brought us straight to the doorstep of the clouds!",
			"Save your strength before walking those Golden Stairs—they stretch high beyond the rim.",
		],
		"smiting": [
			"My jar shattered on the stone! Why is the sky burning bright as noon?!",
			"Run for the open sands! Thunder just ripped the courtyard in half!",
			"Away from the Tower—away from the walls!",
		],
	},
	"foreman": {
		"early": [
			"Keep those brick sleds moving from the kilns to the South Gate! We lose zero daylight!",
			"Every pier inside the Grand Atrium carries a hundred tons of rising masonry. Measure twice!",
			"Stop by the Market Plaza if you need lanterns or rations—the merchants keep this crew marching.",
		],
		"mid": [
			"Three cranes turning, eighteen builders on the active wall—not a bad pace for one afternoon!",
			"The curved staircases inside make supply runs twice as fast as hauling around the outer rim.",
			"Keep clear of swinging timber lines and mind the parapets along the Spiral Ramp.",
		],
		"late": [
			"Ninety meters and climbing! Check every rope splice—one snapped hoist stalls the whole crown.",
			"Look sharp up there! We're almost at the cloud ceiling, and the horizon looks brighter by the minute.",
			"I promised the King a tower reaching heaven itself. We're minutes away from keeping that vow.",
		],
		"complete": [
			"Tools down, everyone! Stand back and look at what our hands raised to the sky!",
			"I've directed bridges and palaces across Shinar, yet nothing rivals that shining Gate above.",
			"Stay watchful near the Golden Stairway. No foreman's whistle can call back what waits beyond it.",
		],
		"smiting": [
			"Sound the retreat horn! Clear the ramp and evacuate the atrium immediately!",
			"The sky is splitting! Every crew, scatter to the dunes—move, move!",
			"By all the gods—fall back! The lightning is tearing the crown apart!",
		],
	},
	"royal_scribe": {
		"early": [
			"Welcome to Babylon, traveler. The Grand Atrium below awaits your inspection, and the bazaar bustles south.",
			"Every brick, palm frond, and silver shekel poured into this monument is entered into the clay archive.",
			"Should you ascend the curved inner stairs, notice the carved lapis reliefs along the ring piers.",
		],
		"mid": [
			"Notice how the shadow of the ziggurat now reaches all the way across the Euphrates bank by dusk.",
			"I have tallied seventeen dialects among the caravan traders below—yet we still share one tongue.",
			"Read the foundation stelae by the plaza when you have a moment; kings love to boast in limestone.",
		],
		"late": [
			"My chronicle reaches its final blank tablet. Whatever unfolds at the summit will define this age.",
			"The mathematicians promised exact geometry, yet the light above the cloud rim defies every angle.",
			"Speak gently on the summit floor—silence carries strangely when one stands among the clouds.",
		],
		"complete": [
			"Behold the Kingdom of Heaven made visible! My reed hand trembles too much to etch a single wedge!",
			"The Golden Stairway invites bold footsteps—yet wise chronicles warn against uninvited trespass.",
			"Remember every glint of sapphire and gold you see here; few eyes are granted such a witness.",
		],
		"smiting": [
			"The heavens reject our ambition! Guard the archives and flee the crumbling piers!",
			"Words fracture in my very ears! What tongue are you speaking?!",
			"Away! The thunder strikes straight through the heart of the city!",
		],
	},
	"temple_priest": {
		"early": [
			"Peace upon your steps within the Grand Atrium. The sacred braziers burn in honor of heaven and earth.",
			"May your climb be steady, traveler. Ambition builds tall walls, yet humility keeps them standing.",
			"Listen to the hush beneath these stone arches—our temple gathers voices from across the river plains.",
		],
		"mid": [
			"With every rising tier, our incense climbs nearer the winds of the upper firmament.",
			"I pray the King remembers the heavens are a sanctuary, not merely a rooftop to be conquered.",
			"Pause beside the glowing sanctuary flame before you continue upward.",
		],
		"late": [
			"The altar braziers lean upward as if bowing to a brightness not yet revealed.",
			"Feel that stillness in the air? Soon the clouds will part, and our city will meet its judgment.",
			"Walk softly upon the Cloud Summit, child of Babylon.",
		],
		"complete": [
			"The veil of heaven stands open above our stone! Kneel in awe, for mortals were never meant to stare so close.",
			"See the Golden Stairway rising into radiance? Gaze with reverence—think long before crossing the Gate.",
			"Blessings rest upon those who marvel without grasping.",
		],
		"smiting": [
			"Heaven answers our pride with fire! Fall to the earth and beg for mercy!",
			"The sanctuary lamps extinguish—flee the wrath pouring down the core!",
			"Turn back from the summit! The Tower falls!",
		],
	},
	"bronze_guard": {
		"early": [
			"Halt—ah, a free citizen of Babylon. Pass freely into the Grand Atrium, and keep your wits on the ramp.",
			"My spear guards the gate, while our bronze smith hammers fresh shields south at the Market Plaza.",
			"Stay clear of the kiln carts hauling hot stone through the outer courtyard.",
		],
		"mid": [
			"All quiet along the South Gate, though watchmen on the upper parapet report fierce crosswinds.",
			"If you're heading up the Spiral Ramp, hug the inner face when gusts roll in off the Tigris.",
			"Trouble stays rare in Babylon—everyone's too busy building or bargaining at the bazaar.",
		],
		"late": [
			"Look at the sky behind the battlements. Brightest cloud bank I've ever stood watch beneath.",
			"My bronze helm vibrates faintly against the wind. Whatever's coming, keep your footing.",
			"Report to the plaza if you see any loose masonry near the lower arches.",
		],
		"complete": [
			"Never saw a gate like THAT in all my tours of duty! Pure blinding gold up there!",
			"Orders say hold the lower gate—so I'll marvel at the Kingdom of Heaven from right here.",
			"Easy on those Golden Stairs, citizen. No bronze shield can turn aside heaven's own wrath.",
		],
		"smiting": [
			"Clear the archway! Move back into the open courtyard—stones are dropping!",
			"Sound the alarm! Lightning struck the summit dead center!",
			"Stay away from the colonnade piers! Fall back now!",
		],
	},
}

var loaded_archetypes: int = 0
var pbr_textured_archetypes: int = 0
var animated_npc_count: int = 0
var active_near_rigs: int = 0
var slot_rebind_count: int = 0
var total_count: int = 0

var _entries: Array = []
var _npc_meta: Array = []
var _last_samples: Array = []
var _vendor_entries: Array = []
var _capsule_shape: CapsuleShape3D
var _builders: Array = []
var _builders_root: Node3D
var active_builder_count: int = 0
var _max_ramp_t: float = 1.0
var _construction_y: float = 16.0
var _construction_active: bool = true

var _talking_npc_id: int = -1
var _talking_target_pos: Vector3 = Vector3.ZERO
var _talking_hold_pos: Vector3 = Vector3.ZERO
var _talking_current_yaw: float = 0.0
var _talking_yaw_init: bool = false
var _last_elapsed: float = 0.0


func _pick_weighted(rng: RandomNumberGenerator, table: Array) -> String:
	var r := rng.randf()
	var acc := 0.0
	for pair in table:
		acc += float(pair[1])
		if r <= acc:
			return pair[0]
	return table[table.size() - 1][0]


func _find_mesh_instance(node: Node) -> MeshInstance3D:
	if node is MeshInstance3D:
		return node as MeshInstance3D
	for child in node.get_children():
		var found := _find_mesh_instance(child)
		if found != null:
			return found
	return null


func _find_animation_player(node: Node) -> AnimationPlayer:
	if node is AnimationPlayer:
		return node as AnimationPlayer
	for child in node.get_children():
		var found := _find_animation_player(child)
		if found != null:
			return found
	return null


func _find_skeleton(node: Node) -> Skeleton3D:
	if node is Skeleton3D:
		return node as Skeleton3D
	for child in node.get_children():
		var found := _find_skeleton(child)
		if found != null:
			return found
	return null


func _polish_npc_material(src_mat: Material, arch: Dictionary) -> StandardMaterial3D:
	var sm: StandardMaterial3D
	if src_mat is StandardMaterial3D:
		sm = (src_mat as StandardMaterial3D).duplicate() as StandardMaterial3D
	else:
		sm = StandardMaterial3D.new()
	if sm.albedo_texture != null:
		sm.vertex_color_use_as_albedo = false
		sm.albedo_color = Color(0.95, 0.93, 0.90)
		# Disable tangent-space normal/ORM maps that produce grazing-angle NaN white/black blotches on gl_compatibility
		sm.normal_enabled = false
		sm.ao_enabled = false
		sm.roughness_texture = null
		sm.metallic_texture = null
	else:
		sm.vertex_color_use_as_albedo = true
		sm.vertex_color_is_srgb = false
	if arch.id == "bronze_guard":
		sm.roughness = 0.58
		sm.metallic = 0.32
		sm.metallic_specular = 0.40
	else:
		sm.roughness = 0.92
		sm.metallic = 0.0
		sm.metallic_specular = 0.12
	sm.cull_mode = BaseMaterial3D.CULL_DISABLED
	return sm


func _extract_archetype_data(arch: Dictionary) -> Dictionary:
	var path := "res://assets/models/npcs/%s.glb" % arch.id
	var packed := load(path) as PackedScene
	if packed != null:
		var inst := packed.instantiate()
		var mi := _find_mesh_instance(inst)
		if mi != null and mi.mesh != null:
			var mesh: Mesh = mi.mesh.duplicate()
			var aabb := mesh.get_aabb()
			var cx := (aabb.position.x + aabb.end.x) * 0.5
			var cz := (aabb.position.z + aabb.end.z) * 0.5
			var offset := Vector3(-cx, -aabb.position.y, -cz)

			var has_pbr_tex := false
			if mesh.get_surface_count() > 0:
				var src_mat := mesh.surface_get_material(0)
				if src_mat is StandardMaterial3D and (src_mat as StandardMaterial3D).albedo_texture != null:
					has_pbr_tex = true
				mesh.surface_set_material(0, _polish_npc_material(src_mat, arch))
			inst.free()
			return {
				"packed": packed,
				"mesh": mesh,
				"offset": offset,
				"from_glb": true,
				"has_pbr_tex": has_pbr_tex,
			}
		inst.free()

	var fallback := CylinderMesh.new()
	fallback.top_radius = 0.18
	fallback.bottom_radius = 0.28
	fallback.height = 1.38
	fallback.radial_segments = 10
	var fmat := StandardMaterial3D.new()
	fmat.albedo_color = Color(0.76, 0.66, 0.52)
	fmat.roughness = 0.90
	fmat.metallic_specular = 0.15
	fallback.material = fmat
	return {
		"packed": null,
		"mesh": fallback,
		"offset": Vector3(0.0, 0.69, 0.0),
		"from_glb": false,
		"has_pbr_tex": false,
	}


func _create_pool_rig(packed: PackedScene, arch: Dictionary, slot_idx: int) -> Dictionary:
	var inst := packed.instantiate() as Node3D
	inst.name = "RigPool_%s_%d" % [arch.id, slot_idx]
	inst.visible = false

	var mi := _find_mesh_instance(inst)
	if mi != null and mi.mesh != null and mi.mesh.get_surface_count() > 0:
		mi.set_surface_override_material(0, _polish_npc_material(mi.get_active_material(0), arch))
		mi.extra_cull_margin = 2.0

	add_child(inst)

	var ap := _find_animation_player(inst)
	if ap != null:
		for key in ap.get_animation_list():
			var anim := ap.get_animation(key)
			if anim != null:
				anim.loop_mode = Animation.LOOP_LINEAR
		if ap.has_animation("Idle"):
			ap.play("Idle")
	return {"node": inst, "ap": ap, "npc_idx": -1, "anim": ""}


func _build_placements() -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = 2100
	var list: Array = []

	var ramp_weights := [
		["brick_mason", 0.42], ["water_carrier", 0.24], ["foreman", 0.16],
		["royal_scribe", 0.10], ["temple_priest", 0.05], ["bronze_guard", 0.03],
	]
	for i in range(170):
		var dir := 1.0 if i % 2 == 0 else -1.0
		list.append({
			"arch": _pick_weighted(rng, ramp_weights),
			"mode": "ramp",
			"t": float(i) / 170.0 + rng.randf() * 0.004,
			"speed": (0.0014 + rng.randf() * 0.0012) * dir,
			"lat": float((i % 5) - 2) * 0.72 + rng.randf_range(-0.09, 0.09),
			"scale": 0.94 + rng.randf() * 0.13,
			"phase": rng.randf() * TAU,
			"freq": 4.8 + rng.randf() * 1.4,
		})

	var atrium_weights := [
		["temple_priest", 0.25], ["royal_scribe", 0.25], ["water_carrier", 0.18],
		["foreman", 0.14], ["brick_mason", 0.10], ["bronze_guard", 0.08],
	]
	for i in range(40):
		var dir := 1.0 if i % 2 == 0 else -1.0
		list.append({
			"arch": _pick_weighted(rng, atrium_weights),
			"mode": "atrium",
			"angle": float(i) / 40.0 * TAU + rng.randf() * 0.15,
			"r": 9.2 + rng.randf() * 19.5,
			"speed": (0.045 + rng.randf() * 0.04) * dir,
			"scale": 0.95 + rng.randf() * 0.11,
			"phase": rng.randf() * TAU,
			"freq": 4.2 + rng.randf() * 1.2,
		})

	var yard_weights := [
		["brick_mason", 0.38], ["water_carrier", 0.26], ["foreman", 0.18],
		["royal_scribe", 0.08], ["bronze_guard", 0.06], ["temple_priest", 0.04],
	]
	for i in range(68):
		var a := float(i) / 68.0 * TAU
		var r := 49.0 + float(i % 7) * 5.2
		var cx := sin(a) * r
		var cz := cos(a) * r
		# Keep wandering yard NPCs clear of the Grand Babylonian Market Plaza stalls, fountain, obelisks & braziers
		if absf(cx) < 24.5 and cz > 48.0 and cz < 84.0:
			cx = (25.5 if cx >= 0.0 else -25.5) + (float(i % 3) * 2.0 * (1.0 if cx >= 0.0 else -1.0))
		list.append({
			"arch": _pick_weighted(rng, yard_weights),
			"mode": "yard",
			"cx": cx,
			"cz": cz,
			"radius": 2.5 + float(i % 4) * 1.4,
			"speed": (0.24 + float(i % 5) * 0.08) * (1.0 if i % 2 == 0 else -1.0),
			"phase": float(i) * 1.13,
			"scale": 0.93 + rng.randf() * 0.14,
			"freq": 4.6 + rng.randf() * 1.4,
		})

	var heroes := [
		{"arch": "bronze_guard", "name": "Captain Shamash-zer", "role": "South Gate Sentry", "x": -3.2, "y": 0.08, "z": 43.2, "yaw": 0.12, "scale": 1.04},
		{"arch": "bronze_guard", "name": "Guard Bel-shar", "role": "South Gate Sentry", "x": 3.2, "y": 0.08, "z": 43.2, "yaw": -0.12, "scale": 1.04},
		{"arch": "bronze_guard", "name": "Guard Nabu-ukin", "role": "Atrium Sentry", "x": -3.2, "y": 0.08, "z": 33.4, "yaw": PI - 0.12, "scale": 1.03},
		{"arch": "bronze_guard", "name": "Guard Sin-muballit", "role": "Atrium Sentry", "x": 3.2, "y": 0.08, "z": 33.4, "yaw": PI + 0.12, "scale": 1.03},
		{"arch": "bronze_guard", "name": "Guard Adad-etir", "role": "North Gate Sentry", "x": -3.1, "y": 0.08, "z": -43.0, "yaw": PI, "scale": 1.02},
		{"arch": "bronze_guard", "name": "Guard Marduk-bel", "role": "North Gate Sentry", "x": 3.1, "y": 0.08, "z": -43.0, "yaw": PI, "scale": 1.02},
		{"arch": "temple_priest", "name": "Priestess Nin-lil", "role": "Temple Priest", "x": -5.4, "y": 0.08, "z": 6.8, "yaw": 2.48, "scale": 1.03},
		{"arch": "temple_priest", "name": "Priest Eanna-shum", "role": "Temple Priest", "x": 5.5, "y": 0.08, "z": 6.6, "yaw": -2.45, "scale": 1.02},
		{"arch": "temple_priest", "name": "High Priest Marduk-etir", "role": "High Priest", "x": 0.0, "y": 0.08, "z": -8.6, "yaw": 0.0, "scale": 1.04},
		{"arch": "royal_scribe", "name": "Itti-Marduk", "role": "Royal Chronicler", "x": -2.4, "y": 0.08, "z": 8.6, "yaw": 2.86, "scale": 1.01},
		{"arch": "royal_scribe", "name": "Nabu-zer-lishir", "role": "Royal Scribe", "x": 2.8, "y": 0.08, "z": 8.4, "yaw": -2.82, "scale": 1.02},
		{"arch": "foreman", "name": "Sin-uballit", "role": "Atrium Foreman", "x": 8.2, "y": 0.08, "z": 18.0, "yaw": -0.65, "scale": 1.03},
		{"arch": "foreman", "name": "Nergal-bela", "role": "Kiln Yard Foreman", "x": -26.5, "y": -999.0, "z": 96.0, "yaw": 0.35, "scale": 1.04},
		{"arch": "brick_mason", "name": "Ea-nasir", "role": "Quarry Mason", "x": -28.4, "y": -999.0, "z": 94.8, "yaw": 0.65, "scale": 1.01},
		{"arch": "water_carrier", "name": "Tashmetum-ilai", "role": "Kiln Water Carrier", "x": -17.8, "y": -999.0, "z": 97.5, "yaw": -0.55, "scale": 1.0},
	]
	for i in range(heroes.size()):
		var h: Dictionary = heroes[i]
		var hy: float = BabelMath.get_terrain_height(h.x, h.z) if h.y < -900.0 else h.y
		list.append({
			"arch": h.arch, "mode": "static", "is_hero": true,
			"name": h.name, "role": h.role,
			"x": h.x, "y": hy, "z": h.z, "yaw": h.yaw, "scale": h.scale, "phase": float(i) * 1.4,
		})

	for v_idx in range(MARKET_VENDORS.size()):
		var v: Dictionary = MARKET_VENDORS[v_idx]
		var vy: float = float(v.y)
		list.append({
			"arch": v.arch, "mode": "static", "is_hero": true, "is_vendor": true,
			"vendor_id": v.vendor_id, "name": v.name, "role": v.role,
			"x": float(v.x), "y": vy, "z": float(v.z), "yaw": float(v.yaw),
			"scale": float(v.scale), "phase": float(v_idx) * 1.7 + 0.4,
		})

	for rp_cfg in [
		{"arch": "royal_scribe", "name": "Ubar-Shamash", "role": "Ramp Chronicler", "t": 0.365, "lat": -1.1, "yaw_off": PI, "scale": 1.02},
		{"arch": "foreman", "name": "Adad-nadin", "role": "Ramp Overseer", "t": 0.372, "lat": 0.8, "yaw_off": 0.0, "scale": 1.03},
	]:
		var rp := BabelMath.get_ramp_point(rp_cfg.t)
		var rp_n := BabelMath.get_ramp_point(minf(1.0, rp_cfg.t + 0.004))
		var rx: float = sin(float(rp.theta)) * (float(rp.r) + float(rp_cfg.lat))
		var rz: float = cos(float(rp.theta)) * (float(rp.r) + float(rp_cfg.lat))
		var tx: float = sin(float(rp_n.theta)) * (float(rp_n.r) + float(rp_cfg.lat)) - rx
		var tz: float = cos(float(rp_n.theta)) * (float(rp_n.r) + float(rp_cfg.lat)) - rz
		list.append({
			"arch": rp_cfg.arch, "mode": "static", "is_hero": true,
			"name": rp_cfg.name, "role": rp_cfg.role,
			"x": rx, "y": float(rp.y) + 0.14, "z": rz,
			"yaw": atan2(tx, tz) + float(rp_cfg.yaw_off), "scale": float(rp_cfg.scale), "phase": 2.1,
		})

	return list


func build() -> void:
	_capsule_shape = CapsuleShape3D.new()
	_capsule_shape.radius = 0.34
	_capsule_shape.height = 1.7

	var placements := _build_placements()
	total_count = placements.size()
	var by_arch := {}
	for arch in ARCHETYPES:
		by_arch[arch.id] = []
	for p in placements:
		by_arch[p.arch].append(p)

	loaded_archetypes = 0
	pbr_textured_archetypes = 0
	animated_npc_count = 0
	_npc_meta.clear()
	_last_samples.clear()
	_vendor_entries.clear()
	var next_npc_id := 0

	for arch in ARCHETYPES:
		var list: Array = by_arch[arch.id]
		if list.is_empty():
			continue
		var data := _extract_archetype_data(arch)
		if data.from_glb:
			loaded_archetypes += 1
		if data.has_pbr_tex:
			pbr_textured_archetypes += 1

		var colliders: Array = []
		var entry_idx := _entries.size()
		for i in range(list.size()):
			var d: Dictionary = list[i]
			var npc_id := next_npc_id
			next_npc_id += 1
			d["npc_id"] = npc_id
			var role_str: String = str(d.get("role", arch.label))
			var name_str: String = str(d.get("name", role_str))
			var meta := {
				"id": npc_id,
				"arch": arch.id,
				"name": name_str,
				"role": role_str,
				"vendor_id": str(d.get("vendor_id", "")),
				"is_vendor": bool(d.get("is_vendor", false)),
				"is_hero": bool(d.get("is_hero", false)),
				"entry_idx": entry_idx,
				"local_idx": i,
			}
			_npc_meta.append(meta)
			_last_samples.append({"pos": Vector3.ZERO, "heading": 0.0, "walk": false, "speed_scale": 1.0})
			if meta.is_vendor:
				_vendor_entries.append(meta)

			var body: CollisionObject3D = null
			if d.mode == "static":
				body = StaticBody3D.new()
				body.name = "NPC_%s_%s" % [arch.id, ("Vendor" if meta.is_vendor else "Hero")]
				body.position = Vector3(d.x, d.y + 0.85, d.z)
			elif d.mode == "atrium" or (d.mode == "yard" and i % 2 == 0):
				var ab := AnimatableBody3D.new()
				ab.name = "NPC_%s" % arch.id
				ab.sync_to_physics = false
				body = ab
			if body != null:
				body.collision_layer = 4
				body.collision_mask = 0
				var cs := CollisionShape3D.new()
				cs.shape = _capsule_shape
				body.add_child(cs)
				add_child(body)
			colliders.append(body)

		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = data.mesh
		mm.instance_count = list.size()

		var mmi := MultiMeshInstance3D.new()
		mmi.name = "NPC_%s" % arch.id
		mmi.multimesh = mm
		mmi.custom_aabb = AABB(Vector3(-220.0, -20.0, -220.0), Vector3(440.0, 140.0, 440.0))
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mmi)

		# Dynamic proximity rig pool (36 live articulated Skeleton3D + AnimationPlayer across ALL zones!)
		var pool: Array = []
		var packed: PackedScene = data.packed
		if packed != null:
			for s in range(int(arch.pool)):
				pool.append(_create_pool_rig(packed, arch, s))
				animated_npc_count += 1

		_entries.append({
			"id": arch.id,
			"mm": mm,
			"list": list,
			"offset": data.offset,
			"colliders": colliders,
			"pool": pool,
		})

	_build_construction_crew()
	update(0.0, Vector3(26.0, 14.0, 152.0))


func set_construction_state(build_y: float, built_ramp_t: float, active: bool) -> void:
	_construction_y = build_y
	_max_ramp_t = clampf(built_ramp_t, 0.145, 1.0)
	_construction_active = active


func _build_construction_crew() -> void:
	_builders_root = Node3D.new()
	_builders_root.name = "ConstructionCrew"
	add_child(_builders_root)

	var block_mat := StandardMaterial3D.new()
	block_mat.albedo_color = Color(0.76, 0.62, 0.44)
	block_mat.roughness = 0.92
	var block_mesh := BoxMesh.new()
	block_mesh.size = Vector3(0.46, 0.28, 0.34)
	block_mesh.material = block_mat

	var mallet_mat := StandardMaterial3D.new()
	mallet_mat.albedo_color = Color(0.40, 0.26, 0.14)
	mallet_mat.roughness = 0.88
	var mallet_mesh := BoxMesh.new()
	mallet_mesh.size = Vector3(0.14, 0.48, 0.14)
	mallet_mesh.material = mallet_mat

	var arch_cache := {}
	for arch in ARCHETYPES:
		if arch.id in ["brick_mason", "foreman", "water_carrier"]:
			arch_cache[arch.id] = {
				"packed": load("res://assets/models/npcs/%s.glb" % arch.id) as PackedScene,
				"arch": arch,
			}

	const CREW_SIZE := 18
	for i in range(CREW_SIZE):
		var role := "hammer"
		var aid := "brick_mason"
		if i % 3 == 1:
			role = "lift"
			aid = "water_carrier" if i % 2 == 0 else "brick_mason"
		elif i % 3 == 2:
			role = "direct"
			aid = "foreman"
		var info: Dictionary = arch_cache.get(aid, {})
		var packed: PackedScene = info.get("packed")
		if packed == null:
			continue

		var inst := packed.instantiate() as Node3D
		inst.name = "Builder_%d_%s" % [i, role]
		var mi := _find_mesh_instance(inst)
		if mi != null and mi.mesh != null and mi.mesh.get_surface_count() > 0:
			mi.set_surface_override_material(0, _polish_npc_material(mi.get_active_material(0), info.arch))
			mi.extra_cull_margin = 2.0
		_builders_root.add_child(inst)

		var sk := _find_skeleton(inst)
		var ap := _find_animation_player(inst)
		if ap != null and ap.has_animation("Idle"):
			ap.play("Idle")
			ap.stop() # Procedural bone poses drive construction actions cleanly

		var prop := MeshInstance3D.new()
		prop.mesh = block_mesh if role == "lift" else mallet_mesh
		prop.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		prop.visible = (role == "lift" or role == "hammer")
		inst.add_child(prop)

		var bone_map := {}
		if sk != null:
			for bname in ["Spine", "Chest", "Head", "UpperArm_L", "UpperArm_R", "Forearm_L", "Forearm_R"]:
				bone_map[bname] = sk.find_bone(bname)

		_builders.append({
			"node": inst,
			"sk": sk,
			"bones": bone_map,
			"prop": prop,
			"role": role,
			"angle": float(i) / float(CREW_SIZE) * TAU,
			"phase": float(i) * 1.19,
			"speed": 2.4 + fmod(float(i) * 0.37, 1.4),
		})
	active_builder_count = _builders.size()


func _update_builders(elapsed: float) -> void:
	if _builders_root == null:
		return
	_builders_root.visible = _construction_active
	if not _construction_active:
		return

	var r_rim := lerpf(40.2, 15.6, clampf((_construction_y - 16.0) / 76.0, 0.0, 1.0)) + 1.05
	for b in _builders:
		var node: Node3D = b.node
		var a: float = float(b.angle) + sin(elapsed * 0.08 + float(b.phase)) * 0.04
		var px := sin(a) * r_rim
		var pz := cos(a) * r_rim
		node.position = Vector3(px, _construction_y + 0.16, pz)
		# Face inward toward the rising tower wall (model faces local +Z)
		node.rotation = Vector3(0.0, atan2(-px, -pz), 0.0)

		var sk: Skeleton3D = b.sk
		var bones: Dictionary = b.bones
		var role: String = b.role
		var t: float = elapsed * float(b.speed) + float(b.phase)
		var prop: MeshInstance3D = b.prop

		if sk != null:
			var spine_i: int = int(bones.get("Spine", -1))
			var ua_l: int = int(bones.get("UpperArm_L", -1))
			var ua_r: int = int(bones.get("UpperArm_R", -1))
			var fa_l: int = int(bones.get("Forearm_L", -1))
			var fa_r: int = int(bones.get("Forearm_R", -1))
			var head_i: int = int(bones.get("Head", -1))

			if role == "hammer":
				# Energetic hammering motion toward wall
				var swing := sin(t * 2.2)
				var lift := clampf(swing, -1.0, 1.0)
				if spine_i >= 0:
					sk.set_bone_pose_rotation(spine_i, Quaternion.from_euler(Vector3(0.14 + lift * 0.10, 0.0, 0.0)))
				if ua_r >= 0:
					sk.set_bone_pose_rotation(ua_r, Quaternion.from_euler(Vector3(-1.15 - lift * 0.65, 0.0, -0.18)))
				if fa_r >= 0:
					sk.set_bone_pose_rotation(fa_r, Quaternion.from_euler(Vector3(-0.75 + lift * 0.45, 0.0, 0.0)))
				if ua_l >= 0:
					sk.set_bone_pose_rotation(ua_l, Quaternion.from_euler(Vector3(-0.55, 0.0, 0.22)))
				if head_i >= 0:
					sk.set_bone_pose_rotation(head_i, Quaternion.from_euler(Vector3(-0.12 + lift * 0.06, 0.0, 0.0)))
				prop.position = Vector3(-0.28, 1.08 + lift * 0.34, 0.50)
				prop.rotation = Vector3(0.45 + lift * 0.9, 0.0, 0.0)
			elif role == "lift":
				# Lifting sandstone block upward onto the active course
				var cyc := (sin(t * 1.1) + 1.0) * 0.5
				if spine_i >= 0:
					sk.set_bone_pose_rotation(spine_i, Quaternion.from_euler(Vector3(0.22 * (1.0 - cyc), 0.0, 0.0)))
				if ua_l >= 0:
					sk.set_bone_pose_rotation(ua_l, Quaternion.from_euler(Vector3(-0.75 - cyc * 0.85, 0.0, 0.18)))
				if ua_r >= 0:
					sk.set_bone_pose_rotation(ua_r, Quaternion.from_euler(Vector3(-0.75 - cyc * 0.85, 0.0, -0.18)))
				if fa_l >= 0:
					sk.set_bone_pose_rotation(fa_l, Quaternion.from_euler(Vector3(-0.55, 0.0, 0.0)))
				if fa_r >= 0:
					sk.set_bone_pose_rotation(fa_r, Quaternion.from_euler(Vector3(-0.55, 0.0, 0.0)))
				prop.position = Vector3(0.0, 0.92 + cyc * 0.65, 0.52)
				prop.rotation = Vector3.ZERO
			else:
				# Foreman directing cranes & signaling upward
				var wave := sin(t * 1.45)
				if ua_r >= 0:
					sk.set_bone_pose_rotation(ua_r, Quaternion.from_euler(Vector3(-1.35 + wave * 0.45, 0.0, -0.25)))
				if fa_r >= 0:
					sk.set_bone_pose_rotation(fa_r, Quaternion.from_euler(Vector3(-0.35 + wave * 0.30, 0.0, 0.0)))
				if ua_l >= 0:
					sk.set_bone_pose_rotation(ua_l, Quaternion.from_euler(Vector3(-0.35 - wave * 0.25, 0.0, 0.2)))
				if head_i >= 0:
					sk.set_bone_pose_rotation(head_i, Quaternion.from_euler(Vector3(-0.22, wave * 0.35, 0.0)))


func _sample_npc(d: Dictionary, elapsed: float) -> Dictionary:
	var pos := Vector3.ZERO
	var heading := 0.0
	var is_walking := false
	var speed_scale := 1.0

	if d.mode == "ramp":
		is_walking = true
		var span := maxf(0.08, _max_ramp_t - 0.01)
		var raw := fposmod(float(d.t) + elapsed * float(d.speed), span * 2.0)
		var t := raw if raw <= span else (span * 2.0 - raw)
		var dir_sgn := 1.0 if raw <= span else -1.0
		var dt_step := 0.0025 * dir_sgn
		var t_ahead := clampf(t + dt_step, 0.0, 1.0)
		var rp := BabelMath.get_ramp_point(t)
		var rp_n := BabelMath.get_ramp_point(t_ahead)
		var rx: float = sin(float(rp.theta)) * (float(rp.r) + float(d.lat))
		var rz: float = cos(float(rp.theta)) * (float(rp.r) + float(d.lat))
		var nx: float = sin(float(rp_n.theta)) * (float(rp_n.r) + float(d.lat))
		var nz: float = cos(float(rp_n.theta)) * (float(rp_n.r) + float(d.lat))
		heading = atan2(nx - rx, nz - rz)
		pos = Vector3(rx, float(rp.y) + 0.14, rz)
		speed_scale = clampf(absf(float(d.speed)) / 0.002, 0.85, 1.35)
	elif d.mode == "atrium":
		is_walking = true
		var ang: float = float(d.angle) + elapsed * float(d.speed)
		var x := sin(ang) * float(d.r)
		var z := cos(ang) * float(d.r)
		var sgn := 1.0 if float(d.speed) >= 0.0 else -1.0
		heading = atan2(cos(ang) * sgn, -sin(ang) * sgn)
		pos = Vector3(x, 0.08, z)
		speed_scale = clampf(absf(float(d.speed)) * float(d.r) / 1.4, 0.75, 1.25)
	elif d.mode == "yard":
		is_walking = true
		var ang: float = elapsed * float(d.speed) + float(d.phase)
		var x: float = float(d.cx) + cos(ang) * float(d.radius)
		var z: float = float(d.cz) + sin(ang) * float(d.radius)
		var y := BabelMath.get_terrain_height(x, z)
		var sgn := 1.0 if float(d.speed) >= 0.0 else -1.0
		heading = atan2(-sin(ang) * sgn, cos(ang) * sgn)
		pos = Vector3(x, y, z)
		speed_scale = clampf(absf(float(d.speed)) * float(d.radius) / 1.4, 0.75, 1.25)
	else:
		pos = Vector3(float(d.x), float(d.y), float(d.z))
		heading = float(d.yaw)
		is_walking = false
		speed_scale = 1.0

	return {"pos": pos, "heading": heading, "walk": is_walking, "speed_scale": speed_scale}


func get_nearest_interactable(player_pos: Vector3, player_forward: Vector3, max_dist: float = 4.8) -> Dictionary:
	if _npc_meta.is_empty():
		return {}
	var fwd_xz := Vector2(player_forward.x, player_forward.z)
	if fwd_xz.length_squared() > 0.0001:
		fwd_xz = fwd_xz.normalized()
	else:
		fwd_xz = Vector2(0.0, -1.0)

	var best_score := 99999.0
	var best_result := {}
	for i in range(_npc_meta.size()):
		var sample: Dictionary = _last_samples[i]
		var pos: Vector3 = sample.pos
		var dy := absf(pos.y - player_pos.y)
		if dy > 3.2:
			continue
		var dx := pos.x - player_pos.x
		var dz := pos.z - player_pos.z
		var dist_xz := sqrt(dx * dx + dz * dz)
		var dist := sqrt(dx * dx + dz * dz + dy * dy * 0.35)
		if dist > max_dist:
			continue
		var dot := 1.0
		if dist_xz > 0.05:
			dot = (dx / dist_xz) * fwd_xz.x + (dz / dist_xz) * fwd_xz.y
		var meta: Dictionary = _npc_meta[i]
		# Prefer NPCs in front of player and give Market Vendors a gentle tie-break bonus
		var facing_weight := 1.0 - 0.42 * clampf(dot, -0.5, 1.0)
		var vendor_bonus := -0.35 if bool(meta.is_vendor) else (-0.12 if bool(meta.is_hero) else 0.0)
		var score := dist * facing_weight + vendor_bonus
		if score < best_score:
			best_score = score
			best_result = {
				"id": int(meta.id),
				"name": str(meta.name),
				"role": str(meta.role),
				"pos": pos,
				"dist": dist,
				"arch": str(meta.arch),
				"is_vendor": bool(meta.is_vendor),
			}
	return best_result


func get_npc_position(npc_id: int) -> Vector3:
	if npc_id < 0 or npc_id >= _last_samples.size():
		return Vector3(0.0, -999.0, 0.0)
	return _last_samples[npc_id].pos as Vector3


func set_talking_npc(npc_id: int, target_pos: Vector3) -> void:
	if npc_id < 0 or npc_id >= _last_samples.size():
		clear_talking_npc()
		return
	if _talking_npc_id != npc_id:
		_talking_npc_id = npc_id
		var cur: Dictionary = _last_samples[npc_id]
		_talking_hold_pos = cur.pos as Vector3
		_talking_current_yaw = float(cur.heading)
		_talking_yaw_init = true
	_talking_target_pos = target_pos


func clear_talking_npc() -> void:
	_talking_npc_id = -1
	_talking_yaw_init = false


func get_dialogue_lines(npc_id: int, phase: String = "BUILDING", progress: float = 0.0) -> Array[String]:
	var bucket := "early"
	if phase == "SMITING":
		bucket = "smiting"
	elif phase == "COMPLETE":
		bucket = "complete"
	elif progress >= 0.80:
		bucket = "late"
	elif progress >= 0.35:
		bucket = "mid"

	var result: Array[String] = []
	if npc_id >= 0 and npc_id < _npc_meta.size():
		var meta: Dictionary = _npc_meta[npc_id]
		var vid: String = str(meta.vendor_id)
		if not vid.is_empty() and VENDOR_DIALOGUES.has(vid):
			var vmap: Dictionary = VENDOR_DIALOGUES[vid]
			var vlines: Array = vmap.get(bucket, vmap.get("early", []))
			for l in vlines:
				result.append(str(l))
			if not result.is_empty():
				return result
		var aid: String = str(meta.arch)
		if ARCH_DIALOGUES.has(aid):
			var amap: Dictionary = ARCH_DIALOGUES[aid]
			var alines: Array = amap.get(bucket, amap.get("early", []))
			for l in alines:
				result.append(str(l))
			if not result.is_empty():
				return result

	result.append("Peace upon your steps in Babylon, traveler.")
	return result


func update(elapsed: float, viewer_pos: Vector3 = Vector3.ZERO) -> void:
	var dt := clampf(elapsed - _last_elapsed, 0.001, 0.1) if _last_elapsed > 0.0 else 0.016
	_last_elapsed = elapsed
	var bind_d2 := RIG_BIND_DIST * RIG_BIND_DIST
	var release_d2 := RIG_RELEASE_DIST * RIG_RELEASE_DIST
	var zero_xf := Transform3D(Basis().scaled(Vector3.ZERO), Vector3(0.0, -500.0, 0.0))
	var bound_total := 0

	for entry in _entries:
		var mm: MultiMesh = entry.mm
		var list: Array = entry.list
		var offset: Vector3 = entry.offset
		var colliders: Array = entry.colliders
		var pool: Array = entry.pool

		# Sample all NPCs & track distances to viewer
		var samples: Array = []
		samples.resize(list.size())
		var dist2_list: Array = []
		dist2_list.resize(list.size())
		var candidates: Array = []

		for i in range(list.size()):
			var d: Dictionary = list[i]
			var npc_id: int = int(d.get("npc_id", -1))
			var s := _sample_npc(d, elapsed)
			if npc_id == _talking_npc_id and npc_id >= 0:
				var hold_pos := _talking_hold_pos if _talking_yaw_init else (s.pos as Vector3)
				var look_yaw := atan2(_talking_target_pos.x - hold_pos.x, _talking_target_pos.z - hold_pos.z)
				_talking_current_yaw = lerp_angle(_talking_current_yaw, look_yaw, clampf(dt * 8.5, 0.0, 1.0))
				s = {"pos": hold_pos, "heading": _talking_current_yaw, "walk": false, "speed_scale": 1.0}
			samples[i] = s
			if npc_id >= 0 and npc_id < _last_samples.size():
				_last_samples[npc_id] = s
			var col: CollisionObject3D = colliders[i]
			if col != null and d.mode != "static":
				col.position = (s.pos as Vector3) + Vector3(0.0, 0.85, 0.0)
			if not pool.is_empty():
				var d2 := (s.pos as Vector3).distance_squared_to(viewer_pos)
				if npc_id == _talking_npc_id and npc_id >= 0:
					d2 = 0.0 # Prioritize talking NPC in the live articulated rig pool
				dist2_list[i] = d2
				if d2 <= bind_d2:
					candidates.append([d2, i])

		# Sticky slot ownership with distance hysteresis (eliminates per-frame rank-swap thrashing!)
		var rig_bound_set := {}
		var free_slots: Array = []
		for slot in range(pool.size()):
			var r: Dictionary = pool[slot]
			var idx: int = int(r.npc_idx)
			if idx >= 0 and idx < list.size() and float(dist2_list[idx]) <= release_d2:
				rig_bound_set[idx] = slot
			else:
				r.npc_idx = -1
				free_slots.append(slot)

		# Collect unbound candidates sorted nearest-first
		var unbound: Array = []
		for pair in candidates:
			if not rig_bound_set.has(pair[1]):
				unbound.append(pair)
		unbound.sort_custom(func(a, b): return a[0] < b[0])

		var u_ptr := 0
		# Fill any free slots first
		while not free_slots.is_empty() and u_ptr < unbound.size():
			var slot: int = free_slots.pop_back()
			var npc_i: int = unbound[u_ptr][1]
			u_ptr += 1
			var r: Dictionary = pool[slot]
			r.npc_idx = npc_i
			rig_bound_set[npc_i] = slot
			slot_rebind_count += 1

		# Evict farthest bound slot ONLY if an unbound candidate is at least EVICT_MARGIN closer
		while u_ptr < unbound.size():
			var cand_d := sqrt(float(unbound[u_ptr][0]))
			var cand_i: int = unbound[u_ptr][1]
			var far_slot := -1
			var far_d := -1.0
			for slot in range(pool.size()):
				var b_idx: int = int(pool[slot].npc_idx)
				if b_idx >= 0:
					var bd := sqrt(float(dist2_list[b_idx]))
					if bd > far_d:
						far_d = bd
						far_slot = slot
			if far_slot >= 0 and far_d > cand_d + EVICT_MARGIN:
				var old_idx: int = int(pool[far_slot].npc_idx)
				rig_bound_set.erase(old_idx)
				pool[far_slot].npc_idx = cand_i
				rig_bound_set[cand_i] = far_slot
				slot_rebind_count += 1
				u_ptr += 1
			else:
				break

		# Update every rig in place (never re-seek already-bound NPCs!)
		for slot in range(pool.size()):
			var r: Dictionary = pool[slot]
			var rnode: Node3D = r.node
			var npc_i: int = int(r.npc_idx)
			if npc_i >= 0:
				var d: Dictionary = list[npc_i]
				var s: Dictionary = samples[npc_i]
				rnode.visible = true
				rnode.position = s.pos
				rnode.rotation = Vector3(0.0, float(s.heading), 0.0)
				rnode.scale = Vector3.ONE * float(d.scale)

				var ap: AnimationPlayer = r.ap
				if ap != null:
					var want := "Walk" if s.walk else "Idle"
					var was_bound_id: int = int(r.get("last_npc_idx", -2))
					if r.anim != want or was_bound_id != npc_i:
						r.anim = want
						r["last_npc_idx"] = npc_i
						if ap.has_animation(want):
							ap.play(want)
							var alen := ap.get_animation(want).length
							if alen > 0.01:
								ap.seek(fposmod(float(d.phase) + elapsed * float(s.speed_scale), alen), true)
					ap.speed_scale = float(s.speed_scale)
				bound_total += 1
			else:
				rnode.visible = false
				r["last_npc_idx"] = -2

		for i in range(list.size()):
			if rig_bound_set.has(i):
				mm.set_instance_transform(i, zero_xf)
			else:
				var d: Dictionary = list[i]
				var s: Dictionary = samples[i]
				var sc := Vector3.ONE * float(d.scale)
				var basis := Basis.from_euler(Vector3(0.0, float(s.heading), 0.0)).scaled(sc)
				mm.set_instance_transform(i, Transform3D(basis, (s.pos as Vector3) + basis * offset))

	active_near_rigs = bound_total
	_update_builders(elapsed)
