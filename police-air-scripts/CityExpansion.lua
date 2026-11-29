--==================================================
-- MOGG CITY EXPANSION 1.1
-- Road network, districts, waterfront and city ground
-- ServerScriptService/Services/CityExpansionController
--==================================================

local Workspace = game:GetService("Workspace")

local map = Workspace:WaitForChild("Map")

-- Wait until the original CityBuilder has finished creating the core.
local core = map:WaitForChild("GeneratedCity")
local deadline = os.clock() + 90

repeat
	task.wait(0.5)
until (core:FindFirstChild("CityGround")
	and core:FindFirstChild("GYM")
	and core:FindFirstChild("ROOFTOP CLUB"))
	or os.clock() > deadline

if not core:FindFirstChild("CityGround") then
	warn("[MOGG CITY EXPANSION] Original city did not finish loading. Expansion cancelled.")
	return
end

-- Keep this system separate so the original CityBuilder cannot delete it.
local oldExpansion = map:FindFirstChild("ExpandedCity")
if oldExpansion then
	oldExpansion:Destroy()
end

local expansion = Instance.new("Folder")
expansion.Name = "ExpandedCity"
expansion.Parent = map

local groundFolder = Instance.new("Folder")
groundFolder.Name = "Ground"
groundFolder.Parent = expansion

local roadsFolder = Instance.new("Folder")
roadsFolder.Name = "Roads"
roadsFolder.Parent = expansion

local districtFolder = Instance.new("Folder")
districtFolder.Name = "Districts"
districtFolder.Parent = expansion

local waterfrontFolder = Instance.new("Folder")
waterfrontFolder.Name = "Waterfront"
waterfrontFolder.Parent = expansion

local C = {
	Grass = Color3.fromRGB(54, 83, 58),
	Asphalt = Color3.fromRGB(38, 42, 49),
	Concrete = Color3.fromRGB(112, 115, 119),
	Curb = Color3.fromRGB(158, 156, 145),
	Yellow = Color3.fromRGB(225, 184, 70),
	White = Color3.fromRGB(220, 220, 210),
	Water = Color3.fromRGB(27, 91, 112),
	WaterEdge = Color3.fromRGB(82, 105, 104),
	Wood = Color3.fromRGB(111, 77, 51),
}

local function makePart(parent, name, size, cf, color, material)
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = cf
	p.Anchored = true
	p.Color = color
	p.Material = material or Enum.Material.Concrete
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.CastShadow = true
	p.Parent = parent
	return p
end

--==================================================
-- LAND: 760 x 620 STUDS, TILED AROUND THE ORIGINAL CITY
-- The original 320 x 220 core remains untouched.
--==================================================

makePart(groundFolder, "WestGround",
	Vector3.new(220, 2, 620), CFrame.new(-270, -1, -0),
	C.Grass, Enum.Material.Grass)

makePart(groundFolder, "EastGround",
	Vector3.new(220, 2, 620), CFrame.new(270, -1, -0),
	C.Grass, Enum.Material.Grass)

makePart(groundFolder, "NorthGround",
	Vector3.new(320, 2, 200), CFrame.new(0, -1, -210),
	C.Grass, Enum.Material.Grass)

makePart(groundFolder, "SouthGround",
	Vector3.new(320, 2, 190), CFrame.new(0, -1, 205),
	C.Grass, Enum.Material.Grass)

--==================================================
-- ROAD GENERATOR 2.0
-- Coordinates: +X east, +Z south (-Z north).
--
-- Every route is made of straight pieces and circular arcs.
--  * Arc pieces are joined with round discs, so the outer edge of a
--    curve never shows wedge-shaped gaps.
--  * Every road end either sits exactly on the centre line of the road
--    it joins (T-junction) or is closed with a round cap.
--  * Each route gets its own surface height (a few thousandths apart),
--    so overlapping junction surfaces never flicker.
--  * Lane markings are trimmed automatically wherever another road
--    crosses or joins, so no lines run across junctions.
--==================================================

local ROAD_STYLES = {
	-- Gate: same width and lane offsets as the existing core road (44 / +-7.5)
	Gate      = {color = C.Asphalt,  material = Enum.Material.Asphalt,  centerDouble = true, lanes = {7.5}},
	Boulevard = {color = C.Asphalt,  material = Enum.Material.Asphalt,  centerDouble = true, laneFactor = 0.25, edges = true},
	Main      = {color = C.Asphalt,  material = Enum.Material.Asphalt,  centerDouble = true, laneFactor = 0.25, edges = true},
	Secondary = {color = C.Asphalt,  material = Enum.Material.Asphalt,  centerDouble = true, edges = true},
	Local     = {color = C.Asphalt,  material = Enum.Material.Asphalt,  centerDash = true},
	Promenade = {color = C.Concrete, material = Enum.Material.Concrete},
}

local ROAD_TOP_BASE = 0.22   -- the core road surface is at 0.21
local ROAD_TOP_STEP = 0.003

local routeCounter = 0
local roadSegments = {}      -- every straight / arc piece, used to trim markings
local routeFolders = {}

local function routeFolder(name, roadType, width)
	local folder = routeFolders[name]
	if not folder then
		folder = Instance.new("Folder")
		folder.Name = name
		folder.Parent = roadsFolder
		routeFolders[name] = folder
	end
	return folder
end

-- Centre line with filleted corners. Returns a list of {x, z, arc}.
local function buildPath(points, radius)
	local path = {{x = points[1][1], z = points[1][2], arc = false}}
	for i = 2, #points - 1 do
		local p0, p1, p2 = points[i - 1], points[i], points[i + 1]
		local d1x, d1z = p1[1] - p0[1], p1[2] - p0[2]
		local d2x, d2z = p2[1] - p1[1], p2[2] - p1[2]
		local l1 = math.sqrt(d1x * d1x + d1z * d1z)
		local l2 = math.sqrt(d2x * d2x + d2z * d2z)
		d1x, d1z, d2x, d2z = d1x / l1, d1z / l1, d2x / l2, d2z / l2

		local cross = d1x * d2z - d1z * d2x
		local dot = math.max(-1, math.min(1, d1x * d2x + d1z * d2z))
		local turn = math.acos(dot)

		if turn > math.rad(3) then
			local r = radius or 30
			local tangent = r * math.tan(turn / 2)
			assert(tangent < l1 and tangent < l2, "corner radius too large")

			local sign = cross > 0 and 1 or -1
			local nx, nz = -d1z * sign, d1x * sign           -- towards the arc centre
			local ex, ez = p1[1] - d1x * tangent, p1[2] - d1z * tangent
			local cx, cz = ex + nx * r, ez + nz * r
			local vx, vz = -nx * r, -nz * r                  -- centre -> entry point
			local steps = math.max(4, math.ceil(turn / math.rad(7.5)))

			for k = 0, steps do
				local a = sign * turn * k / steps
				local ca, sa = math.cos(a), math.sin(a)
				table.insert(path, {x = cx + vx * ca - vz * sa, z = cz + vx * sa + vz * ca, arc = true})
			end
		else
			table.insert(path, {x = p1[1], z = p1[2], arc = false})
		end
	end
	local last = points[#points]
	table.insert(path, {x = last[1], z = last[2], arc = false})
	return path
end

local function roadDisc(parent, name, x, z, diameter, top, style)
	local disc = makePart(parent, name,
		Vector3.new(top, diameter, diameter),
		CFrame.new(x, top / 2, z) * CFrame.Angles(0, 0, math.pi / 2),
		style.color, style.material)
	disc.Shape = Enum.PartType.Cylinder
	return disc
end

local function route(name, points, width, roadType, opts)
	opts = opts or {}
	local style = ROAD_STYLES[roadType]
	routeCounter = routeCounter + 1
	local id = routeCounter
	local top = ROAD_TOP_BASE + ROAD_TOP_STEP * id
	local folder = routeFolder(name, roadType, width)
	local path = buildPath(points, opts.radius)

	for i = 1, #path - 1 do
		local a, b = path[i], path[i + 1]
		local dx, dz = b.x - a.x, b.z - a.z
		local len = math.sqrt(dx * dx + dz * dz)
		if len > 0.05 then
			dx, dz = dx / len, dz / len
			local isArc = a.arc and b.arc
			local mid = Vector3.new((a.x + b.x) / 2, top / 2, (a.z + b.z) / 2)

			makePart(folder, name,
				Vector3.new(width, top, len + 0.05),
				CFrame.lookAt(mid, mid + Vector3.new(dx, 0, dz)),
				style.color, style.material)

			table.insert(roadSegments, {
				route = id, style = style, roadType = roadType, width = width, top = top,
				x1 = a.x, z1 = a.z, dx = dx, dz = dz, len = len, arc = isArc, folder = folder,
			})
		end
	end

	-- round joins: every arc node gets a disc as wide as the road
	for _, node in ipairs(path) do
		if node.arc then
			roadDisc(folder, name .. "_Join", node.x, node.z, width, top - 0.002, style)
		end
	end

	-- round caps for dead ends / turn-arounds
	local capSize = opts.capDiameter or width
	if opts.capStart then
		roadDisc(folder, name .. "_Cap", path[1].x, path[1].z, capSize, top - 0.002, style)
	end
	if opts.capEnd then
		roadDisc(folder, name .. "_Cap", path[#path].x, path[#path].z, capSize, top - 0.002, style)
	end
end

--==================================================
-- NETWORK
-- Junction rule: a road that ends on another road ends exactly on that
-- road's centre line. Widths only change inside a junction.
--==================================================

local ROUTES = {
	{name = "WestMainRoad", roadType = "Gate", width = 44, points = {{-150, 0}, {-190, 0}}},
	{name = "WestMainRoad", roadType = "Main", width = 38, points = {{-190, 0}, {-300, 0}}},
	{name = "WestMainRoad", roadType = "Main", width = 38, points = {{-300, -225}, {-300, 0}}},
	{name = "EastMainRoad", roadType = "Gate", width = 44, points = {{150, 0}, {190, 0}}},
	{name = "EastMainRoad", roadType = "Main", width = 38, points = {{190, 0}, {300, 0}}},
	{name = "EastMainRoad", roadType = "Main", width = 38, points = {{300, -225}, {300, 0}}},
	{name = "CoastalBoulevard", roadType = "Boulevard", width = 48, points = {{-352, -225}, {352, -225}}, capStart = true, capEnd = true},
	{name = "ShoppingRoad", roadType = "Main", width = 38, points = {{-300, 0}, {-300, 278}, {-190, 278}}, radius = 22},
	{name = "SuburbsRoad", roadType = "Main", width = 38, points = {{300, 0}, {300, 278}, {190, 278}}, radius = 22},
	{name = "SouthRoad", roadType = "Main", width = 38, points = {{-190, 278}, {190, 278}}},
	{name = "WestAvenue", roadType = "Secondary", width = 24, points = {{-190, -225}, {-190, 278}}},
	{name = "EastAvenue", roadType = "Secondary", width = 24, points = {{190, -225}, {190, 278}}},
	{name = "EliteRoad", roadType = "Secondary", width = 24, points = {{-190, 185}, {190, 185}}},
	{name = "IndustrialStreet", roadType = "Local", width = 14, points = {{-352, -110}, {-190, -110}}, capStart = true},
	{name = "DowntownStreet", roadType = "Local", width = 14, points = {{352, -110}, {190, -110}}, capStart = true},
	{name = "ShoppingStreetA", roadType = "Local", width = 14, points = {{-352, 100}, {-190, 100}}, capStart = true},
	{name = "ShoppingStreetB", roadType = "Local", width = 14, points = {{-352, 185}, {-190, 185}}, capStart = true},
	{name = "SuburbsStreetA", roadType = "Local", width = 14, points = {{352, 100}, {190, 100}}, capStart = true},
	{name = "SuburbsStreetB", roadType = "Local", width = 14, points = {{352, 185}, {190, 185}}, capStart = true},
	{name = "WaterfrontPromenade", roadType = "Promenade", width = 18, points = {{-372, -298}, {372, -298}}},
}

for _, r in ipairs(ROUTES) do
	route(r.name, r.points, r.width, r.roadType, r)
end

--==================================================
-- LANE MARKINGS (after all roads exist, so crossings are known)
--==================================================

local function coveredByOtherRoad(x, z, routeId, margin)
	for _, s in ipairs(roadSegments) do
		if s.route ~= routeId then
			local rx, rz = x - s.x1, z - s.z1
			local along = rx * s.dx + rz * s.dz
			local across = -rx * s.dz + rz * s.dx
			if along >= -margin and along <= s.len + margin
				and math.abs(across) <= s.width / 2 + margin then
				return true
			end
		end
	end
	return false
end

-- Stretches of a piece that are not covered by any other road.
local function freeRuns(s)
	local runs, runStart, previous = {}, nil, 0
	local step = 0.5
	local count = math.ceil(s.len / step)
	for i = 0, count do
		local d = math.min(s.len, i * step)
		local blocked = coveredByOtherRoad(s.x1 + s.dx * d, s.z1 + s.dz * d, s.route, 1.2)
		if not blocked and runStart == nil then
			runStart = d
		elseif blocked and runStart ~= nil then
			table.insert(runs, {runStart, previous})
			runStart = nil
		end
		previous = d
	end
	if runStart ~= nil then
		table.insert(runs, {runStart, s.len})
	end
	return runs
end

local function insideRun(runs, d0, d1)
	for _, run in ipairs(runs) do
		if d0 >= run[1] and d1 <= run[2] then
			return true
		end
	end
	return false
end

local function marking(parent, name, s, d0, d1, offset, thickness, color)
	local length = d1 - d0
	if length < 0.3 then return end
	local d = (d0 + d1) / 2
	local sideX, sideZ = -s.dz, s.dx
	local pos = Vector3.new(
		s.x1 + s.dx * d + sideX * offset,
		s.top + 0.02,
		s.z1 + s.dz * d + sideZ * offset)
	local p = makePart(parent, name,
		Vector3.new(thickness, 0.035, length),
		CFrame.lookAt(pos, pos + Vector3.new(s.dx, 0, s.dz)),
		color, Enum.Material.SmoothPlastic)
	p.CanCollide = false
	p.CastShadow = false
end

for _, s in ipairs(roadSegments) do
	local style = s.style
	local hasMarkings = style.centerDouble or style.centerDash or style.edges
	if hasMarkings and s.len > 0.5 then
		local runs = freeRuns(s)
		local folder = s.folder

		for _, run in ipairs(runs) do
			local d0, d1 = run[1], run[2]
			if style.centerDouble then
				-- on arcs the pieces overlap a little so the line stays closed
				local extra = s.arc and 0.15 or 0
				for _, off in ipairs({-0.28, 0.28}) do
					marking(folder, "CenterLine", s, d0 - extra, d1 + extra, off, 0.13, C.Yellow)
				end
			end
			if not s.arc and style.edges and d1 - d0 > 4 then
				local edge = s.width / 2 - 1.5
				for _, off in ipairs({-edge, edge}) do
					marking(folder, "EdgeLine", s, d0 + 0.5, d1 - 0.5, off, 0.2, C.White)
				end
			end
		end

		if not s.arc then
			local laneOffsets = style.lanes or (style.laneFactor and {s.width * style.laneFactor}) or nil
			if laneOffsets then
				for _, laneOff in ipairs(laneOffsets) do
					for d = 10, s.len - 5, 19 do
						if insideRun(runs, d - 2.5, d + 2.5) then
							marking(folder, "LaneMark", s, d - 2.5, d + 2.5, -laneOff, 0.16, C.White)
							marking(folder, "LaneMark", s, d - 2.5, d + 2.5, laneOff, 0.16, C.White)
						end
					end
				end
			end
			if style.centerDash then
				for d = 6, s.len - 4, 10 do
					if insideRun(runs, d - 2, d + 2) then
						marking(folder, "CenterDash", s, d - 2, d + 2, 0, 0.14, C.White)
					end
				end
			end
		end
	end
end


--==================================================
-- WATERFRONT / HARBOR
--==================================================

makePart(waterfrontFolder, "NorthWater",
	Vector3.new(760, 0.8, 110),
	CFrame.new(0, -0.15, -365),
	C.Water, Enum.Material.Glass).Transparency = 0.18

makePart(waterfrontFolder, "HarborSeawall",
	Vector3.new(760, 2.2, 2),
	CFrame.new(0, 0.8, -310),
	C.WaterEdge, Enum.Material.Concrete)

-- Marina pier and small side platforms.
makePart(waterfrontFolder, "MarinaPier",
	Vector3.new(16, 0.8, 46),
	CFrame.new(0, 0.35, -330),
	C.Wood, Enum.Material.WoodPlanks)

for _, x in ipairs({-7, 7}) do
	for _, z in ipairs({-315, -330, -345}) do
		makePart(waterfrontFolder, "PierSupport",
			Vector3.new(1.2, 3.5, 1.2),
			CFrame.new(x, -1.2, z),
			C.Wood, Enum.Material.Wood)
	end
end

for _, x in ipairs({-8, 8}) do
	makePart(waterfrontFolder, "PierRail",
		Vector3.new(0.35, 1.8, 42),
		CFrame.new(x, 1.55, -330),
		C.Wood, Enum.Material.Wood)
end

--==================================================
-- DISTRICT ENTRY SIGNS
--==================================================

local function districtSign(name, x, z, color)
	local sign = Instance.new("Model")
	sign.Name = name:gsub("%s+", "") .. "EntrySign"
	sign.Parent = districtFolder

	makePart(sign, "Post",
		Vector3.new(0.7, 9, 0.7),
		CFrame.new(x, 4.5, z),
		Color3.fromRGB(48, 52, 58), Enum.Material.Metal)

	local panel = makePart(sign, "Panel",
		Vector3.new(22, 5, 0.7),
		CFrame.new(x, 10.5, z),
		color, Enum.Material.Metal)

	local gui = Instance.new("SurfaceGui")
	gui.Name = "DistrictName"
	gui.Face = Enum.NormalId.Front
	gui.CanvasSize = Vector2.new(900, 220)
	gui.LightInfluence = 0
	gui.Parent = panel

	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Text = name:upper()
	label.TextColor3 = Color3.fromRGB(245, 242, 230)
	label.TextStrokeTransparency = 0.35
	label.TextScaled = true
	label.Font = Enum.Font.GothamBlack
	label.Parent = gui
end

districtSign("INDUSTRIAL", -340, -25, Color3.fromRGB(174, 91, 48))
districtSign("DOWNTOWN", 340, -15, Color3.fromRGB(48, 92, 130))
districtSign("SHOPPING DISTRICT", -340, 245, Color3.fromRGB(180, 125, 48))
districtSign("SUBURBS", 340, 250, Color3.fromRGB(83, 119, 77))
districtSign("ELITE DISTRICT", -80, 253.5, Color3.fromRGB(132, 105, 150))
districtSign("WATERFRONT", 0, -255, Color3.fromRGB(44, 125, 135))


--==================================================
-- PHASE 03: PLOT PLANNER 2.0  (footprints only - no buildings yet)
-- Every lot is a rectangle given by its edges {minX, maxX, minZ, maxZ}.
-- Lots keep at least 3 studs distance from every road edge and from
-- each other, and stay outside the existing core (x +-160, z +-110).
-- "Front" = the side that faces the access road
--           (N = -Z, S = +Z, E = +X, W = -X).
-- Tier: Landmark = hand-built building, Standard = modular building,
--       Reserved = open decision (not final).
--==================================================

local plotsFolder = Instance.new("Folder")
plotsFolder.Name = "BuildingPlots"
plotsFolder.Parent = expansion

local plotColors = {
	Industrial = Color3.fromRGB(177, 91, 52),
	Downtown = Color3.fromRGB(65, 112, 151),
	Shopping = Color3.fromRGB(190, 139, 57),
	Suburbs = Color3.fromRGB(91, 133, 87),
	Elite = Color3.fromRGB(145, 111, 163),
	Waterfront = Color3.fromRGB(54, 145, 151),
	City = Color3.fromRGB(235, 196, 72),
}

local districtFolders = {}

local function makePlot(district, name, purpose, tier, minX, maxX, minZ, maxZ, front)
	local x, z = (minX + maxX) / 2, (minZ + maxZ) / 2
	local width, depth = maxX - minX, maxZ - minZ

	local group = districtFolders[district]
	if not group then
		group = Instance.new("Folder")
		group.Name = district
		group.Parent = plotsFolder
		districtFolders[district] = group
	end

	local model = Instance.new("Model")
	model.Name = district .. "_" .. (name:gsub("%s+", ""))
	model:SetAttribute("District", district)
	model:SetAttribute("Purpose", purpose)
	model:SetAttribute("Tier", tier)
	model:SetAttribute("Front", front)
	model:SetAttribute("CenterX", x)
	model:SetAttribute("CenterZ", z)
	model:SetAttribute("Width", width)
	model:SetAttribute("Depth", depth)
	model:SetAttribute("MinX", minX)
	model:SetAttribute("MaxX", maxX)
	model:SetAttribute("MinZ", minZ)
	model:SetAttribute("MaxZ", maxZ)
	model.Parent = group

	-- Plot models are metadata for building generation, lighting and roads.
	-- Do not create planning outlines, stakes or proposed entrances in play.
	-- Keep only short-range labels for actual gameplay destinations.
	local important={
		['Auto Workshop']='AUTO SHOP',['Underground Fight Club']='FIGHT CLUB',
		['MOGG Tower']='MOGG TOWER',['Old Bank']='AURA BANK',['Mega Mall']='MOGG MEGA MALL',
		['Jawline Clinic']='JAWLINE CLINIC',['Iron Temple Gym']='IRON TEMPLE GYM',
		['Waterfront Hotel']='WATERFRONT HOTEL',['Marina Services']='MARINA SERVICES',
	}
	local title=important[name]
	if not title then return end
	local lx,lz=x,z
	if front=='N' then lz=minZ elseif front=='S' then lz=maxZ elseif front=='W' then lx=minX elseif front=='E' then lx=maxX end
	local marker=makePart(model,'LandmarkLabelAnchor',Vector3.new(.1,.1,.1),CFrame.new(lx,7,lz),C.White,Enum.Material.SmoothPlastic)
	marker.Transparency=1; marker.CanCollide=false; marker.CanTouch=false; marker.CanQuery=false; marker.CastShadow=false
	local billboard=Instance.new('BillboardGui')
	billboard.Name='LandmarkLabel'; billboard.Adornee=marker
	billboard.Size=UDim2.fromOffset(180,28); billboard.MaxDistance=95; billboard.AlwaysOnTop=false; billboard.LightInfluence=0; billboard.Parent=marker
	local label=Instance.new('TextLabel')
	label.Size=UDim2.fromScale(1,1); label.BackgroundTransparency=1; label.Text=title
	label.TextColor3=Color3.fromRGB(245,242,230); label.TextStrokeTransparency=.25; label.TextSize=15; label.Font=Enum.Font.GothamBold; label.Parent=billboard

end

local PLOTS = {
	-- INDUSTRIAL
	{"Industrial", "Factory Site", "Factory", "Landmark", -278, -205, -198, -122, "S"},
	{"Industrial", "Warehouse A", "Warehouse", "Standard", -374, -322, -198, -162, "E"},
	{"Industrial", "Warehouse B", "Warehouse", "Standard", -374, -322, -158, -122, "E"},
	{"Industrial", "Scrapyard", "Scrap Yard", "Standard", -278, -205, -100, -58, "S"},
	{"Industrial", "Auto Workshop", "Workshop", "Standard", -278, -205, -54, -22, "S"},
	{"Industrial", "Underground Fight Club", "Fight Club", "Landmark", -374, -322, -100, -50, "E"},
	-- DOWNTOWN
	{"Downtown", "MOGG Tower", "Major Landmark", "Landmark", 211, 271, -189, -129, "S"},
	{"Downtown", "Old Bank", "Landmark", "Landmark", 322, 374, -198, -154, "W"},
	{"Downtown", "Office Block A", "Offices", "Standard", 322, 374, -150, -120, "W"},
	{"Downtown", "Parking Structure", "Parking", "Standard", 205, 278, -100, -52, "S"},
	{"Downtown", "Office Tower B", "Offices", "Standard", 205, 278, -48, -22, "S"},
	{"Downtown", "Office Tower C", "Offices", "Standard", 322, 374, -100, -50, "W"},
	-- SHOPPING
	{"Shopping", "Mega Mall", "Major Landmark", "Landmark", -278, -205, 22, 90, "N"},
	{"Shopping", "Electronics Store", "Retail", "Standard", -374, -322, 22, 90, "E"},
	{"Shopping", "Fashion District", "Retail", "Standard", -278, -205, 110, 175, "N"},
	{"Shopping", "Street Market", "Market", "Standard", -374, -322, 110, 175, "E"},
	{"Shopping", "Food Court", "Food Court", "Standard", -277, -205, 195, 255, "N"},
	{"Shopping", "Retail Row", "Retail", "Standard", -374, -322, 195, 225, "E"},
	-- SUBURBS
	{"Suburbs", "House A1", "House", "Standard", 205, 239, 22, 52, "N"},
	{"Suburbs", "House A2", "House", "Standard", 244, 278, 22, 52, "N"},
	{"Suburbs", "House A3", "House", "Standard", 205, 239, 60, 90, "S"},
	{"Suburbs", "House A4", "House", "Standard", 244, 278, 60, 90, "S"},
	{"Suburbs", "Local Shopping", "Retail", "Standard", 322, 374, 22, 90, "W"},
	{"Suburbs", "Apartment Complex", "Residential", "Landmark", 205, 278, 110, 175, "N"},
	{"Suburbs", "Basketball Court", "Activity", "Standard", 322, 374, 110, 150, "W"},
	{"Suburbs", "House B1", "House", "Standard", 205, 239, 195, 223, "N"},
	{"Suburbs", "House B2", "House", "Standard", 244, 278, 195, 223, "N"},
	{"Suburbs", "House B3", "House", "Standard", 205, 239, 228, 256, "S"},
	{"Suburbs", "House B4", "House", "Standard", 244, 277, 228, 255, "S"},
	{"Suburbs", "Apartment Block B", "Residential", "Standard", 322, 374, 195, 225, "W"},
	-- ELITE
	{"Elite", "Jawline Clinic", "Major Landmark", "Landmark", -175, -115, 114, 170, "S"},
	{"Elite", "Private Training", "Activity", "Standard", -105, -25, 114, 170, "S"},
	{"Elite", "Iron Temple Gym", "Major Landmark", "Landmark", -15, 70, 114, 170, "S"},
	{"Elite", "Elite Villa N1", "Villa", "Standard", 80, 125, 114, 170, "S"},
	{"Elite", "Elite Villa N2", "Villa", "Standard", 130, 175, 114, 170, "S"},
	{"Elite", "Elite Villa S1", "Villa", "Standard", -171, -109, 200, 248, "N"},
	{"Elite", "Elite Villa S2", "Villa", "Standard", -101, -39, 200, 248, "N"},
	{"Elite", "Elite Villa S3", "Villa", "Standard", -31, 31, 200, 248, "N"},
	{"Elite", "Elite Villa S4", "Villa", "Standard", 39, 101, 200, 248, "N"},
	{"Elite", "Elite Villa S5", "Villa", "Standard", 109, 171, 200, 248, "N"},
	-- WATERFRONT
	{"Waterfront", "Waterfront Hotel", "Hotel", "Landmark", -364, -304, -286, -252, "S"},
	{"Waterfront", "Restaurant W1", "Restaurant", "Standard", -296, -266, -286, -252, "S"},
	{"Waterfront", "Fish Market", "Market", "Standard", -258, -194, -286, -252, "S"},
	{"Waterfront", "Restaurant W2", "Restaurant", "Standard", -186, -156, -286, -252, "S"},
	{"Waterfront", "Boat Rental", "Marina", "Standard", -148, -110, -286, -252, "S"},
	{"Waterfront", "Viewpoint West", "Viewpoint", "Standard", -102, -70, -286, -262, "N"},
	{"Waterfront", "Promenade Plaza", "Plaza", "Landmark", -62, 62, -286, -262, "N"},
	{"Waterfront", "Viewpoint East", "Viewpoint", "Standard", 70, 102, -286, -262, "N"},
	{"Waterfront", "Marina Services", "Marina", "Standard", 110, 148, -286, -252, "S"},
	{"Waterfront", "Restaurant E1", "Restaurant", "Standard", 156, 186, -286, -252, "S"},
	{"Waterfront", "Yacht Club", "Marina", "Landmark", 194, 254, -286, -252, "S"},
	{"Waterfront", "Restaurant E2", "Restaurant", "Standard", 262, 292, -286, -252, "S"},
	{"Waterfront", "Restaurant Row", "Restaurant", "Standard", 300, 364, -286, -252, "S"},
	-- CITY
	{"City", "MOGG City Stadium", "Site proposal - open", "Reserved", -75, 75, -190, -126, "S"},
}

for _, plot in ipairs(PLOTS) do
	makePlot(table.unpack(plot))
end

--==================================================
-- FINISHED
--==================================================

print("======================================")
print("       MOGG CITY EXPANSION 1.1")
print("======================================")
print("Original city preserved.")
print("Expanded land: 760 x 620 studs.")
print("Road network rebuilt: arcs, clean junctions, trimmed markings.")
print(#PLOTS .. " invisible building plot records ready.")
print("Waterfront, harbor pier and promenade created.")
print("Six district entry signs created.")
print("Traffic routes and buildings are the next build phase.")
print("======================================")
