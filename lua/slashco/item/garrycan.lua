local ITEM = {}

ITEM.IsSecondary = true
ITEM.Model = "models/props_junk/metalgascan.mdl"
ITEM.Name = "GarryCan"
ITEM.EntClass = "sc_garrycan"
ITEM.Icon = "slashco/ui/icons/items/item_1"
ITEM.Price = 0
ITEM.Description = "GasCan_desc"
ITEM.CamPos = Vector(80, 0, 0)
ITEM.SpeedPriority = 10
ITEM.IsSpawnable = false
ITEM.IsFuel = true

local GarryCanKilling = false

function ITEM.OnDie(ply)
	timer.Remove("GarryCanKilling")
	timer.Remove("GarryCanSounds")
end

function ITEM.MaxAllowed()
	return 0
end

function ITEM.PreDrop(ply)
	timer.Remove("GarryCanKilling")
	timer.Remove("GarryCanSounds")
end

function ITEM.OnSwitchFrom(ply)
	timer.Remove("GarryCanKilling")
	timer.Remove("GarryCanSounds")
end

function ITEM.OnDrop(ply)
	timer.Remove("GarryCanKilling")
	timer.Remove("GarryCanSounds")
end

function ITEM.ItemDropped(ply)
	timer.Remove("GarryCanKilling")
	timer.Remove("GarryCanSounds")
	return nil
end

function ITEM.OnUse(ply)
	timer.Remove("GarryCanKilling")
	timer.Remove("GarryCanSounds")
	return nil
end

function ITEM.OnPickUp(ply)
	timer.Create("GarryCanKilling", 1, 0, function()
		ply:TakeDamage(1, self, nil)
	end)
	timer.Create("GarryCanSounds", math.random(5, 10), 0, function()
		local idx = math.random(1, 5)
		SlashCo.AudioSystem.PlaySound({
			soundPath = "ambient/atmosphere/hole_hit" .. idx .. ".wav",
			identifier = "GarryCanSounds" .. idx,
			minDistance = 250,
			maxDistance = 500,
			entity = ply,
			volume = 2,
			fadeIn = 0,
		})
	end)
end

function ITEM.Speed(ply)
	return SlashCo.IsActivePerk(ply, "extremelybuff") and 200 or 150
end

function ITEM.EquipSound()
	return "slashco/survivor/gascan_pickup" .. math.random(1, 3) .. ".mp3"
end

ITEM.ViewModel = {
	model = ITEM.Model,
	pos = Vector(60, 0, 0),
	angle = Angle(0, 90, 90),
	size = Vector(0.5, 0.5, 0.5),
	color = color_white,
	surpresslightning = false,
	material = "",
	skin = 0,
	bodygroup = {}
}
ITEM.WorldModel = {
	holdtype = "duel",
	model = ITEM.Model,
	bone = "ValveBiped.Bip01_R_Hand",
	pos = Vector(-2.597, 10.909, 1.557),
	angle = Angle(0, -10, 180),
	size = Vector(1, 1, 1),
	color = color_white,
	surpresslightning = false,
	material = "",
	skin = 0,
	bodygroup = {}
}

SlashCo.RegisterItem(ITEM, "GarryCan")