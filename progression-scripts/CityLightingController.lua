
--==================================================
-- MOGG CITY - CITY LIGHTING CONTROLLER 2.0
-- One single street lamp style for the whole city.
-- ServerScriptService/Services/CityLightingController
--
-- What this version does differently:
--  * Removes the old CityBuilder lamps (StreetLight models and
--    SidewalkLightSource points) so old and new lamps are never mixed.
--  * Places lamps beside the road, never on it: every candidate is
--    checked against the real road surfaces (crossing streets, curves,
--    round caps), the building plots and the district signs.
--  * Lamps on both sides are staggered and spaced wider, and the
--    arm always points towards the road.
--  * Night switching is left to DayNightController (it already
--    toggles every light), so there is no second on/off logic.
--==================================================

local Workspace = game:GetService("Workspace")

local map = Workspace:WaitForChild("Map")
local expansion = map:WaitForChild("ExpandedCity", 180)

if not expansion then
	warn("[CITY LIGHTING] ExpandedCity not found.")
	return
end

local roadsFolder = expansion:WaitForChild("Roads", 60)
local plotsFolder = expansion:WaitForChild("BuildingPlots", 60)
local districtFolder = expansion:FindFirstChild("Districts")

if not roadsFolder or not plotsFolder then
	warn("[CITY LIGHTING] Roads or BuildingPlots missing.")
	return
end

--==================================================
-- SETTINGS
--==================================================

local SETTINGS = {
	PoleHeight = 13,
	LightRange = 38,
	LightBrightness = 2.2,
	MinLampDistance = 18,   -- no two lamps closer than this
	RoadClearance = 0.8,    -- base must stay this far off any road surface
	PlotClearance = 0.6,    -- ... and off every building plot
	SignClearance = 3,

	PoleColor = Color3.fromRGB(35, 40, 45),
	WarmColor = Color3.fromRGB(255, 190, 125),
	FixtureColor = Color3.fromRGB(255, 211, 158),
}

--==================================================
-- REMOVE OLD LAMPS
--==================================================

local removedOld = 0
local core = map:FindFirstChild("GeneratedCity")

if core then
	for _, object in ipairs(core:GetChildren()) do
		if (object.Name == "StreetLight" and object:IsA("Folder"))
			or (object.Name == "SidewalkLightSource" and object:IsA("BasePart")) then
			object:Destroy()
			removedOld = removedOld + 1
		end
	end
end

local old = expansion:FindFirstChild("CityLighting")
if old then
	old:Destroy()
end

local folder = Instance.new("Folder")
folder.Name = "CityLighting"
folder.Parent = expansion

--==================================================
-- OBSTACLES (read from the real geometry)
--==================================================

local MARKINGS = {CenterLine = true, EdgeLine = true, LaneMark = true, CenterDash = true}

local roadParts = {}
for _, object in ipairs(roadsFolder:GetDescendants()) do
	if object:IsA("BasePart") and not MARKINGS[object.Name] then
		table.insert(roadParts, {
			cf = object.CFrame,
			size = object.Size,
			round = object.Shape == Enum.PartType.Cylinder,
		})
	end
end

local function onRoad(x, z, margin)
	local point = Vector3.new(x, 0, z)
	for _, road in ipairs(roadParts) do
		if road.round then
			local dx, dz = x - road.cf.Position.X, z - road.cf.Position.Z
			local radius = road.size.Y / 2 + margin
			if dx * dx + dz * dz <= radius * radius then
				return true
			end
		else
			local local3 = road.cf:PointToObjectSpace(Vector3.new(x, road.cf.Position.Y, z))
			if math.abs(local3.X) <= road.size.X / 2 + margin
				and math.abs(local3.Z) <= road.size.Z / 2 + margin then
				return true
			end
		end
	end
	return false
end

local plots = {}
for _, model in ipairs(plotsFolder:GetDescendants()) do
	if model:IsA("Model") and model:GetAttribute("MinX") then
		table.insert(plots, {
			model:GetAttribute("MinX"), model:GetAttribute("MaxX"),
			model:GetAttribute("MinZ"), model:GetAttribute("MaxZ"),
		})
	end
end

local function inPlot(x, z, margin)
	for _, p in ipairs(plots) do
		if x > p[1] - margin and x < p[2] + margin and z > p[3] - margin and z < p[4] + margin then
			return true
		end
	end
	return false
end

local signSpots = {}
if districtFolder then
	for _, object in ipairs(districtFolder:GetDescendants()) do
		if object:IsA("BasePart") and object.Name == "Post" then
			table.insert(signSpots, object.Position)
		end
	end
end

local function nearSign(x, z)
	for _, position in ipairs(signSpots) do
		-- sign panels are 22 wide, so keep clear of the whole panel
		if math.abs(x - position.X) < 11 + SETTINGS.SignClearance
			and math.abs(z - position.Z) < SETTINGS.SignClearance + 1 then
			return true
		end
	end
	return false
end

--==================================================
-- LAMP MODEL
--==================================================

local function makePart(name, size, cf, color, material, parent)
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.CFrame = cf
	part.Anchored = true
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	part.CastShadow = true
	part.Color = color
	part.Material = material
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Parent = parent
	return part
end

-- The arm (local -Z) points along (towardX, towardZ).
local function createLamp(x, z, towardX, towardZ)
	local model = Instance.new("Model")
	model.Name = "StreetLamp"
	model.Parent = folder

	local yaw = math.atan2(-towardX, -towardZ)
	-- Sit on the real sidewalk surface, not the global Y=0 plane.
	local params=RaycastParams.new()
	params.FilterType=Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances={map}
	params.RespectCanCollide=true; params.IgnoreWater=true
	local y=-math.huge
	for _,off in ipairs({Vector2.zero,Vector2.new(-.85,-.85),Vector2.new(-.85,.85),Vector2.new(.85,-.85),Vector2.new(.85,.85)}) do
		local hit=Workspace:Raycast(Vector3.new(x+off.X,4,z+off.Y),Vector3.new(0,-12,0),params)
		if hit then y=math.max(y,hit.Position.Y) end
	end
	if y==-math.huge then y=0 end
	local cf = CFrame.new(x, y+.025, z) * CFrame.Angles(0, yaw, 0)
	local height = SETTINGS.PoleHeight

	makePart("LampBase", Vector3.new(2.2, 0.7, 2.2), cf * CFrame.new(0, 0.35, 0),
		SETTINGS.PoleColor, Enum.Material.Metal, model)
	makePart("LampPole", Vector3.new(0.65, height, 0.65), cf * CFrame.new(0, height / 2 + 0.5, 0),
		SETTINGS.PoleColor, Enum.Material.Metal, model)
	makePart("LampArm", Vector3.new(0.45, 0.45, 4.5), cf * CFrame.new(0, height + 0.2, -2),
		SETTINGS.PoleColor, Enum.Material.Metal, model)
	local housing = makePart("LampHousing", Vector3.new(2.4, 0.55, 3.2), cf * CFrame.new(0, height, -4),
		SETTINGS.PoleColor, Enum.Material.Metal, model)
	local lens = makePart("LampLens", Vector3.new(2.05, 0.12, 2.75), cf * CFrame.new(0, height - 0.34, -4),
		SETTINGS.FixtureColor, Enum.Material.Neon, model)
	makePart("LampTop", Vector3.new(2.5, 0.2, 3.3), cf * CFrame.new(0, height + 0.38, -4),
		SETTINGS.PoleColor, Enum.Material.Metal, model)

	local light = Instance.new("PointLight")
	light.Name = "StreetLight"
	light.Color = SETTINGS.WarmColor
	light.Brightness = SETTINGS.LightBrightness
	light.Range = SETTINGS.LightRange
	light.Shadows = false          -- hundreds of shadow-casting lights are very expensive
	light.Parent = lens

	model.PrimaryPart = housing
end

--==================================================
-- PLACEMENT
--==================================================

local placed = {}
local rejected = {road = 0, plot = 0, sign = 0, close = 0}

local function tooClose(x, z)
	local limit = SETTINGS.MinLampDistance * SETTINGS.MinLampDistance
	for _, p in ipairs(placed) do
		local dx, dz = x - p[1], z - p[2]
		if dx * dx + dz * dz < limit then
			return true
		end
	end
	return false
end

local function tryLamp(x, z, towardX, towardZ, checked)
	if checked then
		if onRoad(x, z, SETTINGS.RoadClearance) then rejected.road = rejected.road + 1 return end
		if inPlot(x, z, SETTINGS.PlotClearance) then rejected.plot = rejected.plot + 1 return end
		if nearSign(x, z) then rejected.sign = rejected.sign + 1 return end
	end
	if tooClose(x, z) then rejected.close = rejected.close + 1 return end
	table.insert(placed, {x, z})
	createLamp(x, z, towardX, towardZ)
end

-- Lamps beside a straight road.
--   halfWidth : half of the road width (lamp stands 1.5 studs outside the edge)
--   sides     : "both" (staggered) or "positive" (one side only)
local function roadLine(x1, z1, x2, z2, halfWidth, spacing, sides)
	local dx, dz = x2 - x1, z2 - z1
	local length = math.sqrt(dx * dx + dz * dz)
	dx, dz = dx / length, dz / length
	local nx, nz = -dz, dx
	local offset = halfWidth + 1.5

	local count = math.floor((length - 8) / spacing)
	local startAt = (length - count * spacing) / 2

	for i = 0, count do
		local d = startAt + i * spacing
		-- positive side
		tryLamp(x1 + dx * d + nx * offset, z1 + dz * d + nz * offset, -nx, -nz, true)
		if sides == "both" then
			-- negative side is shifted by half a spacing -> staggered
			local d2 = d + spacing / 2
			if d2 < length - 4 then
				tryLamp(x1 + dx * d2 - nx * offset, z1 + dz * d2 - nz * offset, nx, nz, true)
			end
		end
	end
end

--==================================================
-- CORE CITY (existing road is 44 wide, sidewalks z = +-22..32)
-- One lamp every 54 studs on each sidewalk, arm over the road.
--==================================================

for _, x in ipairs({-135, -81, -27, 27, 81, 135}) do
	tryLamp(x, -29, 0, 1, false)   -- north sidewalk, arm towards the road
	tryLamp(x, 29, 0, -1, false)   -- south sidewalk
end

--==================================================
-- EXPANDED CITY
--==================================================

-- Main roads (38 wide)
roadLine(-190, 0, -300, 0, 19, 60, "both")
roadLine(190, 0, 300, 0, 19, 60, "both")
roadLine(-300, -225, -300, 278, 19, 60, "both")
roadLine(300, -225, 300, 278, 19, 60, "both")
roadLine(-190, 278, 190, 278, 19, 60, "both")

-- Coastal Boulevard (48 wide)
roadLine(-352, -225, 352, -225, 24, 60, "both")

-- Avenues and EliteRoad (24 wide)
roadLine(-190, -225, -190, 278, 12, 64, "both")
roadLine(190, -225, 190, 278, 12, 64, "both")
roadLine(-190, 185, 190, 185, 12, 64, "both")

-- Local streets (14 wide): one side only
roadLine(-352, -110, -190, -110, 7, 60, "positive")
roadLine(190, -110, 352, -110, 7, 60, "positive")
roadLine(-352, 100, -190, 100, 7, 60, "positive")
roadLine(-352, 185, -190, 185, 7, 60, "positive")
roadLine(190, 100, 352, 100, 7, 60, "positive")
roadLine(190, 185, 352, 185, 7, 60, "positive")

-- Waterfront promenade (18 wide): land side only
roadLine(-372, -298, 372, -298, 9, 50, "positive")

print("======================================")
print("       MOGG CITY LIGHTING 2.0")
print("======================================")
print("Old lamps removed:", removedOld)
print("Street lamps placed:", #placed)
print("Rejected (road/plot/sign/too close):",
	rejected.road, rejected.plot, rejected.sign, rejected.close)
print("Night switching: DayNightController")
print("======================================")
