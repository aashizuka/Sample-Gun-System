--By PersistentMoon/Shizuka, this module requires an UnreliableRemoteEvent under it named "Bridge"
local GunModule = {
	R6_SHOOT_INDEX = {
		["Head"] = 3,
		["Torso"] = 1.2,
		["HumanoidRootPart"] = 1.2,
		["Left Arm"] = 0.8,
		["Right Arm"] = 0.8,
		["Right Leg"] = 0.8,
		["Left Leg"] = 0.8,
	},
	R15_SHOOT_INDEX = {
		["Head"] = 3,
		["UpperTorso"] = 1.3,
		["LowerTorso"] = 1.2,
		["HumanoidRootPart"] = 1.2,
		["LeftUpperArm"] = 1,
		["LeftLowerArm"] = 0.8,
		["LeftHand"] = 0.5,
		["LeftUpperLeg"] = 0.9,
		["LeftLowerLeg"] = 0.8,
		["LeftFoot"] = 0.6,
		["RightUpperArm"] = 1,
		["RightLowerArm"] = 0.8,
		["RightHand"] = 0.5,
		["RightUpperLeg"] = 0.9,
		["RightLowerLeg"] = 0.8,
		["RightFoot"] = 0.6,
	},
	TARGET_TAG = "Gun",
	GENERAL_MUZZLE_NAME = "Muzzle",
	PENETRATION_DECAY_FACTOR = 0.8, --reduces damage per penetration
	EFFECT_ENABLED  = true,
	EFFECT_CLIENT_SIDED = false,
	testPrintDebug = false,
}

--shared player tables
local mouseInfo = {}
local shooting = {}
local activated = {}
local lastTs = {}

local function TestEffect(origin:Vector3, goal:Vector3)
	local distance = (goal - origin).Magnitude
	
	local part = Instance.new("Part")
	local debrisFolder = workspace:FindFirstChild("%$Debris")
	if not debrisFolder then
		debrisFolder = Instance.new("Folder")
		debrisFolder.Name = "%$Debris"
		debrisFolder.Parent = workspace
	end
	
	part.Name = "BulletEffect"
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	part.CastShadow = false
	part.Anchored = true
	part.Material = Enum.Material.Neon
	part.Color = Color3.fromRGB(255, 170, 0)
	part.Size = Vector3.new(0.1,0.1, distance)
	part.CFrame = CFrame.lookAt(origin, goal) * CFrame.new(0,0,-distance/2)
	part.Parent = debrisFolder
	
	game:GetService("Debris"):AddItem(part, 0.15)
end

local runService = game:GetService("RunService")
local function ReloadSequence(tool:Tool)
	local currentAmmo = tool:GetAttribute("Ammo") or 0
	local magSize = tool:GetAttribute("MagazineSize") or 15
	local stocked = tool:GetAttribute("StockAmmo") or 0
	
	if stocked > 0 then
		local dt = 0
		local reloadTime = tool:GetAttribute("ReloadTime") or 1
		local reloadCancelled = false
		while true do
			dt += runService.Heartbeat:Wait()
			if dt >= reloadTime then
				break
			end
			
			if not tool.Parent or not tool.Parent:FindFirstChild("Humanoid") then --player unequipped or respawned
				reloadCancelled = true
				break
			end
		end
		
		if reloadCancelled then
			return false
		end
		
		local left = math.min(magSize - currentAmmo, stocked)
		tool:SetAttribute("StockAmmo", stocked - left)
		tool:SetAttribute("Ammo", math.min(left, stocked))
		tool:SetAttribute("MagazineCount", math.ceil((stocked-left)/magSize))
		return true
	else
		print("No ammo left!")
		return false
	end
end

local function CheckAmmo(tool:Tool)
	local currentAmmo = tool:GetAttribute("Ammo") or 0
	if currentAmmo > 0 then
		tool:SetAttribute("Ammo", currentAmmo - 1)
		return true
	else
		ReloadSequence(tool)
		return false
	end
end

local remoteBridge = script.Bridge
local function Shoot(player:Player, tool:Tool)
	if not CheckAmmo(tool) then
		return
	end
	
	local currentMouseInfo = mouseInfo[player.UserId]
	if not currentMouseInfo then
		warn("Cannot shoot, player has no valid mouse info!")
		return
	end
	
	local targetPos = currentMouseInfo.hit.Position
	local raycastParams = RaycastParams.new()
	raycastParams.FilterDescendantsInstances = {player.Character}
	
	local handle = tool:FindFirstChild(GunModule.GENERAL_MUZZLE_NAME or "Muzzle", true) or tool:FindFirstChild("Handle")
	if not handle then
		warn("This tool has no muzzle/handle!")
		return
	end
	
	if not handle:IsA("BasePart") or not handle:IsA("Attachment") then
		warn("This tool has an invalid muzzle/handle!")
		return
	end

	local origin
	if handle:IsA("Attachment") then
		origin = handle.WorldPosition
	else
		origin = handle.Position
	end
	
	local bulletRange = tool:GetAttribute("BulletRange") or 50
	local bulletDamage = tool:GetAttribute("BulletDamage") or 15
	local penetration = tool:GetAttribute("Penetration") or 0
	
	local currentPen = 0
	local direction = (targetPos - origin).Unit
	local function SearchResult(currentResult)
		local model = currentResult.Instance:FindFirstAncestorOfClass("Model")
		local humanoid = model and model:FindFirstChildOfClass("Humanoid")

		if humanoid then
			local shootIndex = model:FindFirstChild("LowerTorso") and GunModule.R15_SHOOT_INDEX or GunModule.R6_SHOOT_INDEX
			local multiplier = shootIndex[currentResult.Instance.Name or "Left Arm"] or 1
			local currentDecay = GunModule.PENETRATION_DECAY_FACTOR ^ currentPen
			local damage = bulletDamage * multiplier * currentDecay
			
			if GunModule.testPrintDebug then
				print("Hit Part:", currentResult.Instance.Name, "Damage Dealt:", damage)
			end
			
			humanoid:TakeDamage(damage)
		end
		
		raycastParams:AddToFilter(humanoid and model or currentResult.Instance)
		return currentResult.Position, (currentResult.Position - origin).Magnitude
	end
	
	local nextOrigin, distanceTraveled = origin, 0
	for i = 0, penetration  do
		currentPen = i

		local nextDirection = direction * (bulletRange - distanceTraveled)
		local result = workspace:Raycast(nextOrigin, nextDirection, raycastParams)
		local goal = result and result.Position or nextOrigin + nextDirection
		
		if GunModule.EFFECT_ENABLED then
			if GunModule.EFFECT_CLIENT_SIDED then
				remoteBridge:FireClient(player, {from = nextOrigin, to = goal})
			else
				task.spawn(function()
					TestEffect(nextOrigin, goal)
				end)
			end
		end
		
		if result and result.Instance then
			nextOrigin, distanceTraveled = SearchResult(result)
		else
			break
		end
	end
end

function GunModule:ApplyGunFunctionality(tool:Tool)
	local character = tool.Parent
	local player = game.Players:GetPlayerFromCharacter(character)
	
	if not player then
		warn("This tool has no valid player")
		return
	end

	local gunFireRate = tool:GetAttribute("FireRate") or 1
	local holding = true
	tool.Activated:Connect(function()
		activated[player.UserId] = true
		local playerKey = shooting[player.UserId]
		if not playerKey then
			shooting[player.UserId] = {}
			playerKey = shooting[player.UserId]
		end
		
		if playerKey[tool] then
			return
		end
		
		playerKey[tool] = true
		while activated[player.UserId] do
			if not holding or tool.Parent ~= character then
				break
			end
			
			Shoot(player, tool)
			task.wait(gunFireRate)
		end
		playerKey[tool] = nil
	end)

	tool.Deactivated:Connect(function()
		activated[player.UserId] = nil
	end)
	
	tool.Equipped:Connect(function()
		holding = true
	end)
	
	tool.Unequipped:Connect(function()
		holding = false
	end)
end

local runService = game:GetService("RunService")
local collectionService = game:GetService("CollectionService")
function GunModule.Init()
	if runService:IsClient() then
		local client = game.Players.LocalPlayer
		local mouse = client:GetMouse()
		runService.RenderStepped:Connect(function(dt)
			local timestamp = tick()
			local toSend = {
				hit = mouse.Hit,
				target = mouse.Target,
				timestamp = timestamp
			}

			remoteBridge:FireServer(toSend)
		end)
		
		remoteBridge.OnClientEvent:Connect(function(info)
			if info and info.from and info.to then
				TestEffect(info.from, info.to)
			end
		end)
		return
	end
	
	local targetTag = GunModule.TARGET_TAG or "Gun"
	local function ApplyGun(ins)
		local character = ins.Parent
		local player = game.Players:GetPlayerFromCharacter(character)

		if not player then
			ins.AncestryChanged:Wait()
		end

		GunModule:ApplyGunFunctionality(ins)
	end
	
	for i, ins in pairs(collectionService:GetTagged(targetTag)) do
		task.spawn(function()
			ApplyGun(ins)
		end)
	end
	
	collectionService:GetInstanceAddedSignal(targetTag):Connect(function(ins)
		ApplyGun(ins)
	end)
	
	game.Players.PlayerAdded:Connect(function(player)
		if not lastTs[player.UserId] then
			lastTs[player.UserId] = 0
		end

		if not mouseInfo[player.UserId] then
			mouseInfo[player.UserId] = {
				hit = CFrame.new(0,0,0),
				target = nil,
			}
		end
	end)

	game.Players.PlayerRemoving:Connect(function(player)
		lastTs[player.UserId] = nil
		activated[player.UserId] = nil
		shooting[player.UserId] = nil
		mouseInfo[player.UserId] = nil
	end)

	remoteBridge.OnServerEvent:Connect(function(player, currentMouseInfo)
		if currentMouseInfo and currentMouseInfo.timestamp and currentMouseInfo.timestamp > (lastTs[player.UserId] or 0) then
			lastTs[player.UserId] = currentMouseInfo.timestamp
			mouseInfo[player.UserId] = currentMouseInfo
		end
	end)
end

return GunModule