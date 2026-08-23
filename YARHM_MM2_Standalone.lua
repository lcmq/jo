--[[
    YARHM MM2 Standalone
    Extracted from message 2.txt.

    The MM2 feature routines are kept from the original source. This file
    replaces only the original YARHM framework/UI and ESP dependency with
    self-contained equivalents.
]]

local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")
local CoreGui = game:GetService("CoreGui")
local LocalPlayer = Players.LocalPlayer

if not getgenv then
    error("This script requires an executor environment that provides getgenv().")
end

local MM2Standalone = {}
getgenv().YARHM_MM2_STANDALONE = MM2Standalone
getgenv().YARHMNetwork = getgenv().YARHMNetwork or {}

-- ============================================================
-- Minimal compatibility layer for the original YARHM functions
-- ============================================================

MM2Standalone.FUNCTIONS = {}

do
    local dialogResult
    local dialogBindable = Instance.new("BindableEvent")

    function MM2Standalone.FUNCTIONS.notification(text)
        text = tostring(text)
        warn("[YARHM MM2] " .. text)
        if MM2Standalone.UI and MM2Standalone.UI.notify then
            MM2Standalone.UI:notify(text)
        end
    end

    function MM2Standalone.FUNCTIONS.dialog(title, text, buttons)
        dialogResult = nil
        if MM2Standalone.UI and MM2Standalone.UI.dialog then
            MM2Standalone.UI:dialog(title, text, buttons)
        else
            dialogResult = buttons and buttons[1] or "OK"
        end
    end

    function MM2Standalone.FUNCTIONS.waitfordialog()
        while dialogResult == nil do
            dialogBindable.Event:Wait()
        end
        return dialogResult
    end

    function MM2Standalone.FUNCTIONS.closedialog()
        dialogResult = nil
        if MM2Standalone.UI and MM2Standalone.UI.closeDialog then
            MM2Standalone.UI:closeDialog()
        end
    end

    function MM2Standalone.FUNCTIONS.refreshlist()
        if MM2Standalone.UI and MM2Standalone.UI.rebuild then
            MM2Standalone.UI:rebuild()
        end
    end
end

-- ============================================================
-- Self-contained ESP replacement
-- ============================================================

MM2Standalone.ESPIndicator = {}

do
    local ESP = {}
    ESP.__index = ESP

    function ESP.new()
        return setmetatable({
            groups = {}
        }, ESP)
    end

    local function destroyObject(obj)
        if obj and obj.Destroy then
            pcall(function() obj:Destroy() end)
        end
    end

    function ESP:Add(target, opts)
        opts = opts or {}
        local group = opts.GroupName or "default"
        self.groups[group] = self.groups[group] or {}

        local model = target
        if not model then return end

        local adornee
        if model:IsA("Model") then
            adornee = model
        elseif model:IsA("BasePart") then
            adornee = model
        else
            return
        end

        local highlight = Instance.new("Highlight")
        highlight.Name = "YARHM_MM2_ESP"
        highlight.Adornee = adornee
        highlight.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
        highlight.FillColor = opts.AccentColor or Color3.new(1,1,1)
        highlight.OutlineColor = opts.AccentColor or Color3.new(1,1,1)
        highlight.FillTransparency = 0.78
        highlight.OutlineTransparency = 0.05
        highlight.Parent = CoreGui

        local label
        if opts.ShowLabel and opts.LabelText then
            local anchor = model:IsA("Model") and model:FindFirstChild("Head")
                or (model:IsA("BasePart") and model)
            if anchor then
                local gui = Instance.new("BillboardGui")
                gui.Name = "YARHM_MM2_ESP_Label"
                gui.Adornee = anchor
                gui.Size = UDim2.fromOffset(150, 28)
                gui.StudsOffset = Vector3.new(0, 2.8, 0)
                gui.AlwaysOnTop = true
                gui.Parent = CoreGui

                local txt = Instance.new("TextLabel")
                txt.BackgroundTransparency = 1
                txt.Size = UDim2.fromScale(1,1)
                txt.Text = tostring(opts.LabelText)
                txt.TextColor3 = opts.AccentColor or Color3.new(1,1,1)
                txt.TextStrokeTransparency = 0
                txt.Font = Enum.Font.GothamBold
                txt.TextSize = 14
                txt.Parent = gui
                label = gui
            end
        end

        table.insert(self.groups[group], {highlight, label})
    end

    function ESP:RemoveGroup(group)
        local entries = self.groups[group]
        if not entries then return end
        for _, pair in ipairs(entries) do
            destroyObject(pair[1])
            destroyObject(pair[2])
        end
        self.groups[group] = {}
    end

    function ESP:ClearAllGroups()
        for group in pairs(self.groups) do
            self:RemoveGroup(group)
        end
    end

    MM2Standalone.ESPIndicator.new = function(...)
        return ESP.new(...)
    end
end

-- ============================================================
-- Original MM2 module
-- ============================================================

local module = {}
module["gameId"] = 0 -- 66654135 -- Restrict module to a certain game ID only. 0 allows all games.

local fu = MM2Standalone.FUNCTIONS
local espindc = MM2Standalone.ESPIndicator





local espcontainer = espindc.new({ArrowEdgePadding = 50, ArrowShowDistanceText = false,})

local playerESP = false
local sheriffAimbot = false
local coinAutoCollect = false
local autoShooting = false
local shootOffset = 2.8
local offsetToPingMult = 1

local predictionAIEngine = false
local predictionOngoing = false

local predictionCooldown = false


local gunDropESP

local trapDetection = false
--local trapESP = Instance.new("Highlight")
--trapESP.Name = "TrapESP"
--trapESP.FillColor = Color3.fromRGB(255, 112, 10)
--trapESP.OutlineColor = Color3.fromRGB(255, 112, 10)
--trapESP.FillTransparency = 0.5


local autoGetDroppedGun = false
local simulateKnifeThrow = false

local localplayer = game:GetService("Players").LocalPlayer

local playerData = {}

local phs = game:GetService("PathfindingService")
local ts = game:GetService("TweenService")
local rs = game:GetService("RunService")

local claimedCoins = {}

local function findMurderer()


	-- Fallback
	for _, i in ipairs(game.Players:GetPlayers()) do
		if i.Backpack:FindFirstChild("Knife") then
			return i
		end
	end

	for _, i in ipairs(game.Players:GetPlayers()) do
		if not i.Character then continue end
		if i.Character:FindFirstChild("Knife") then
			return i
		end
	end

	if playerData then
		for player, data in playerData do
			if data.Role == "Murderer" then
				if game.Players:FindFirstChild(player) then
					return game.Players:FindFirstChild(player)
				end
			end
		end
	end
	return nil
end

local function findSheriff()


	-- Fallback
	for _, i in ipairs(game.Players:GetPlayers()) do
		if i.Backpack:FindFirstChild("Gun") then
			return i
		end
	end

	for _, i in ipairs(game.Players:GetPlayers()) do
		if not i.Character then continue end
		if i.Character:FindFirstChild("Gun") then
			return i
		end
	end


	if playerData then
		for player, data in playerData do
			if data.Role == "Sheriff" then
				if game.Players:FindFirstChild(player) then
					return game.Players:FindFirstChild(player)
				end
			end
		end
	end
	return nil
end

local function findSheriffThatsNotMe()


	-- Fallback
	for _, i in ipairs(game.Players:GetPlayers()) do
		if i == localplayer then continue end
		if i.Backpack:FindFirstChild("Gun") then
			return i
		end
	end

	for _, i in ipairs(game.Players:GetPlayers()) do
		if i == localplayer then continue end
		if not i.Character then continue end
		if i.Character:FindFirstChild("Gun") then
			return i
		end
	end


	if playerData then
		for player, data in playerData do
			if data.Role == "Sheriff" then
				if game.Players:FindFirstChild(player) then
					if game.Players:FindFirstChild(player) == localplayer then continue end
					return game.Players:FindFirstChild(player)
				end
			end
		end
	end
	return nil
end



local hideMeEsp = false
function reloadESP()
	if not playerESP then return end
	espcontainer:RemoveGroup("players")
	local listplayers = game.Players:GetChildren()
	for _, player in ipairs(listplayers) do
		if player == localplayer and hideMeEsp then continue end
		if  player.Character ~= nil then
			local character = player.Character
			if true then

				task.spawn(function()
					if player == findMurderer() then
						espcontainer:Add(character, {
							AccentColor    =  Color3.new(1, 0, 0.0156863),
							ArrowShow        = true,
							ArrowMinDistance       = 999999,           
							ArrowSize         = UDim2.new(0,40,0,40),
							LabelText         = "Murderer",
							ShowLabel         = true,
							GroupName         = "players"
						})
					elseif player == findSheriff() then
						espcontainer:Add(character, {
							AccentColor    =  Color3.new(0, 0.6, 1),
							ArrowShow        = false,
							ShowLabel         = false,
							GroupName         = "players"
						})
					else
						espcontainer:Add(character, {
							AccentColor    =  Color3.new(0, 1, 0.0313725),
							ArrowShow        = false,
							ShowLabel         = false,
							GroupName         = "players"
						})
					end
					--if a then
					--	if not player then return end
					--	a.Adornee = player.Character or player.CharactedAdded:Wait()
					--end
				end)
			end
		end
	end
end



if not game.ReplicatedStorage:WaitForChild("Remotes", 5) then
	fu.dialog("Not MM2", "Looks like this game isn't MM2. Do you want to load the module anyway?", {"Load", "No"})

	if fu.waitfordialog() == "No" then
		fu.closedialog()
		fu.notification("MM2 will not be loaded until you rejoin.", Color3.fromRGB(255, 0, 0), "x")
		return
	end	
	fu.closedialog()
else
	game.ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("Gameplay"):WaitForChild("PlayerDataChanged", 5).OnClientEvent:Connect(function(data)
		playerData = data
		if playerESP then
			reloadESP()
		end
	end)
end


local onTesting = game.GameId == 119460199

--if game.ReplicatedStorage:WaitForChild("UpdatePlayerData", 1) then
--	local UpdatePlayerDataEvent = game.ReplicatedStorage:WaitForChild("UpdatePlayerData", 5)
--	if UpdatePlayerDataEvent then
--		UpdatePlayerDataEvent.OnClientEvent:Connect(function(data)
--			playerData = data
--		end)
--	end
--end

local Players = game:GetService("Players")
local playerToExamineIsSpamJumping = false




local function findNearestPlayer()
	local Players = game:GetService("Players")
	local localPlayer = Players.LocalPlayer

	local nearestPlayer = nil
	local shortestDistance = math.huge

	for _, player in ipairs(Players:GetPlayers()) do
		if player ~= localPlayer and player.Character then 

			local localRootPart = localPlayer.Character:FindFirstChild("HumanoidRootPart")
			local otherRootPart = player.Character:FindFirstChild("HumanoidRootPart")

			if localRootPart and otherRootPart then
				local distance = (localRootPart.Position - otherRootPart.Position).Magnitude

				if distance < shortestDistance then
					shortestDistance = distance
					nearestPlayer = player
				end
			end
		end
	end

	return nearestPlayer
end

function miniFling(playerToFling)
	local a=game.Players.LocalPlayer;local b=a:GetMouse()local c={playerToFling}local d=game:GetService("Players")local e=d.LocalPlayer;local f=false;local g=function(h)local i=e.Character;local j=i and i:FindFirstChildOfClass("Humanoid")local k=j and j.RootPart;local l=h.Character;local m;local n;local o;local p;local q;if l:FindFirstChildOfClass("Humanoid")then m=l:FindFirstChildOfClass("Humanoid")end;if m and m.RootPart then n=m.RootPart end;if l:FindFirstChild("Head")then o=l.Head end;if l:FindFirstChildOfClass("Accessory")then p=l:FindFirstChildOfClass("Accessory")end;if p and p:FindFirstChild("Handle")then q=p.Handle end;if i and j and k then if k.Velocity.Magnitude<50 then getgenv().OldPos=k.CFrame end;if m and m.Sit and not f then end;if o then if o.Velocity.Magnitude>500 then fu.dialog("Player flung","Player is already flung. Fling again?",{"Fling again","No"})if fu.waitfordialog()=="No"then return fu.closedialog()end;fu.closedialog()end elseif not o and q then if q.Velocity.Magnitude>500 then fu.dialog("Player flung","Player is already flung. Fling again?",{"Fling again","No"})if fu.waitfordialog()=="No"then return fu.closedialog()end;fu.closedialog()end end;if o then workspace.CurrentCamera.CameraSubject=o elseif not o and q then workspace.CurrentCamera.CameraSubject=q elseif m and n then workspace.CurrentCamera.CameraSubject=m end;if not l:FindFirstChildWhichIsA("BasePart")then return end;local r=function(s,t,u)k.CFrame=CFrame.new(s.Position)*t*u;i:SetPrimaryPartCFrame(CFrame.new(s.Position)*t*u)k.Velocity=Vector3.new(9e7,9e7*10,9e7)k.RotVelocity=Vector3.new(9e8,9e8,9e8)end;local v=function(s)local w=2;local x=tick()local y=0;repeat if k and m then if s.Velocity.Magnitude<50 then y=y+100;r(s,CFrame.new(0,1.5,0)+m.MoveDirection*s.Velocity.Magnitude/1.25,CFrame.Angles(math.rad(y),0,0))task.wait()r(s,CFrame.new(0,-1.5,0)+m.MoveDirection*s.Velocity.Magnitude/1.25,CFrame.Angles(math.rad(y),0,0))task.wait()r(s,CFrame.new(2.25,1.5,-2.25)+m.MoveDirection*s.Velocity.Magnitude/1.25,CFrame.Angles(math.rad(y),0,0))task.wait()r(s,CFrame.new(-2.25,-1.5,2.25)+m.MoveDirection*s.Velocity.Magnitude/1.25,CFrame.Angles(math.rad(y),0,0))task.wait()r(s,CFrame.new(0,1.5,0)+m.MoveDirection,CFrame.Angles(math.rad(y),0,0))task.wait()r(s,CFrame.new(0,-1.5,0)+m.MoveDirection,CFrame.Angles(math.rad(y),0,0))task.wait()else r(s,CFrame.new(0,1.5,m.WalkSpeed),CFrame.Angles(math.rad(90),0,0))task.wait()r(s,CFrame.new(0,-1.5,-m.WalkSpeed),CFrame.Angles(0,0,0))task.wait()r(s,CFrame.new(0,1.5,m.WalkSpeed),CFrame.Angles(math.rad(90),0,0))task.wait()r(s,CFrame.new(0,1.5,n.Velocity.Magnitude/1.25),CFrame.Angles(math.rad(90),0,0))task.wait()r(s,CFrame.new(0,-1.5,-n.Velocity.Magnitude/1.25),CFrame.Angles(0,0,0))task.wait()r(s,CFrame.new(0,1.5,n.Velocity.Magnitude/1.25),CFrame.Angles(math.rad(90),0,0))task.wait()r(s,CFrame.new(0,-1.5,0),CFrame.Angles(math.rad(90),0,0))task.wait()r(s,CFrame.new(0,-1.5,0),CFrame.Angles(0,0,0))task.wait()r(s,CFrame.new(0,-1.5,0),CFrame.Angles(math.rad(-90),0,0))task.wait()r(s,CFrame.new(0,-1.5,0),CFrame.Angles(0,0,0))task.wait()end else break end until s.Velocity.Magnitude>500 or s.Parent~=h.Character or h.Parent~=d or h.Character~=l or m.Sit or j.Health<=0 or tick()>x+w end;workspace.FallenPartsDestroyHeight=0/0;local z=Instance.new("BodyVelocity")z.Name="EpixVel"z.Parent=k;z.Velocity=Vector3.new(9e8,9e8,9e8)z.MaxForce=Vector3.new(1/0,1/0,1/0)j:SetStateEnabled(Enum.HumanoidStateType.Seated,false)if n and o then if(n.CFrame.p-o.CFrame.p).Magnitude>5 then v(o)else v(n)end elseif n and not o then v(n)elseif not n and o then v(o)elseif not n and not o and p and q then v(q)else fu.notification("Can't find a proper part of target player to fling.")end;z:Destroy()j:SetStateEnabled(Enum.HumanoidStateType.Seated,true)workspace.CurrentCamera.CameraSubject=j;repeat k.CFrame=getgenv().OldPos*CFrame.new(0,.5,0)i:SetPrimaryPartCFrame(getgenv().OldPos*CFrame.new(0,.5,0))j:ChangeState("GettingUp")table.foreach(i:GetChildren(),function(A,B)if B:IsA("BasePart")then B.Velocity,B.RotVelocity=Vector3.new(),Vector3.new()end end)task.wait()until(k.Position-getgenv().OldPos.p).Magnitude<25;workspace.FallenPartsDestroyHeight=getgenv().FPDH else fu.notification("No valid character of said target player. May have died.")end end;g(c[1])
end

function getMap()
	for _, o in ipairs(workspace:GetChildren()) do
		if o:FindFirstChild("CoinContainer") and o:FindFirstChild("Spawns") then
			return o
		end
	end
	return nil
end



--task.spawn(function() 
--	if game:GetService("RunService"):IsStudio() then return end -- :)

--local OldNameCall = nil

--OldNameCall = hookmetamethod(game, "__namecall", function(Self, ...)
--	local Args = {...}
--	local NamecallMethod = getnamecallmethod()

--	if NamecallMethod == "InvokeServer" and Args[1] == 1 and sheriffAimbot then
--		if not findMurderer() then
--			print("No murderer to be shot!")
--		else
--			print("Shot - Intercepting shot to murderer")
--			Args[2] = findMurderer().Character:FindFirstChild("HumanoidRootPart").Position
--		end
--	end

--	return OldNameCall(Self, unpack(Args))
--end)

--end)

-- I honestly don't know what went wrong so if any of you experts know why this stuff aint working make a pull request :praying_hands_emoji:


module["Name"] = "Murder Mystery 2"

-- Player ESP
workspace.ChildAdded:Connect(function(ch)
	if ch == getMap() and playerESP then
		fu.notification("Map has loaded, waiting for roles...")
		repeat
			task.wait(1)
		until findMurderer()

		fu.notification("Player ESP reloaded.")
	end
end)

workspace.ChildRemoved:Connect(function(ch)
	if ch == getMap() and playerESP then
		fu.notification("Game ended, removing Player ESPs.")
		playerData = {}
		espcontainer:ClearAllGroups()
	end
end)

-- Dropped Gun ESP
workspace.DescendantAdded:Connect(function(ch)
	if trapDetection and ch.Name == "Trap" and (ch.Parent:IsA("Folder") or ch.Parent:IsA("Model")) then
		ch.Transparency = 0
		espcontainer:Add(ch, {
			AccentColor    =  Color3.new(1, 0, 0.0156863),
			ArrowShow        = false,
			ShowLabel         = true,
			LabelText         = "Trap",
			GroupName         = "trap"
		})

		fu.notification("Murderer has placed a trap!")
	end

	if gunDropESP and ch.Name == "GunDrop" then
		espcontainer:Add(ch, {
			AccentColor    =  Color3.new(0.952941, 1, 0.0745098),
			ArrowShow        = true,
			ArrowMinDistance       = 999999,      
			ArrowSize         = UDim2.new(0,40,0,40),
			LabelText         = "Dropped gun!",
			ShowLabel         = true,
			GroupName         = "gun"
		})
		--if not script.Parent:FindFirstChild("GunESP") then
		--	local gunesp = Instance.new("Highlight", script.Parent)
		--	gunesp.OutlineTransparency = 1
		--	gunesp.FillColor = Color3.fromRGB(255, 255, 0)
		--	gunesp.Name = "GunESP"
		--	gunesp.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
		--	gunesp.Adornee = ch
		--	gunesp.Enabled = true
		--end
		--script.Parent:FindFirstChild("GunESP").Adornee = ch
		--script.Parent:FindFirstChild("GunESP").Enabled = true
		--local bguiclone = script.Parent.DroppedGunBGUI:Clone()
		--bguiclone.Parent = script.Parent
		--bguiclone.Adornee = ch
		--bguiclone.Enabled = true
		--bguiclone.Name = "DGBGUIClone"
		fu.notification("Gun has been dropped! Find a yellow highlight.")
		if autoGetDroppedGun then
			fu.notification("Auto get dropped gun - Cooling down...")
			task.wait(1)
			if not getMap():FindFirstChild("GunDrop") then fu.notification("No dropped gun to be teleported to.") return end
			local previousPosition = localplayer.Character:GetPivot()
			localplayer.Character:MoveTo(getMap():FindFirstChild("GunDrop").Position)
			localplayer.Backpack.ChildAdded:Wait()
			localplayer.Character:PivotTo(previousPosition)
		end
	end
end)

workspace.DescendantRemoving:Connect(function(ch)
	if gunDropESP and ch.Name == "GunDrop" then
		espcontainer:RemoveGroup("gun")
		fu.notification("Someone has took the dropped gun.")
		task.wait(1)
		fu.notification("The hero is " .. findSheriff().DisplayName .. ".")
		reloadESP()
		--if playerESP then
		--	for _, v in ipairs(script.Parent:GetChildren()) do
		--		if v:IsA("Highlight") then
		--			v:Destroy()
		--		end
		--	end
		--end

		--local listplayers = game.Players:GetChildren()
		--for _, player in ipairs(listplayers) do
		--	if  player.Character ~= nil then
		--		local character = player.Character
		--		if not character:FindFirstChild("PlayerESP") then
		--			local a = Instance.new("Highlight", script.Parent)
		--			a.Name = "PlayerESP"
		--			a.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
		--			a.Adornee = character
		--			a.FillColor = Color3.fromRGB(255, 255, 255)
		--			a.FillTransparency = 0.5
		--			task.spawn(function()
		--				if player == findMurderer() then
		--					local mbgui = script.Parent.MurdererBGUI:Clone()
		--					mbgui.Enabled = true
		--					mbgui.Name = "AppliedMurdererBGUI"
		--					mbgui.Parent = getgenv().YARHM
		--					mbgui.Adornee = character
		--					a.FillColor = Color3.fromRGB(255,0,0)
		--					a.OutlineColor = Color3.fromRGB(255,0,0)
		--				elseif player == findSheriff() then
		--					a.FillColor = Color3.fromRGB(255, 255,0)
		--					a.OutlineColor = Color3.fromRGB(255, 255,0)
		--				else
		--					a.FillColor = Color3.fromRGB(0,255,0)
		--					a.OutlineColor = Color3.fromRGB(0, 255, 0)
		--				end
		--				if a then
		--					if not player then return end
		--					a.Adornee = player.Character or player.CharactedAdded:Wait()
		--				end
		--			end)
		--		end
		--	end
		--end
	end
end)

function getClosestModelToPlayer(player, models)
	local closestModel = nil
	local closestDistance = math.huge 

	local playerPosition = player.Character.HumanoidRootPart.Position

	for _, model in ipairs(models) do
		local modelPosition = model:GetPivot().Position
		local distance = (modelPosition - playerPosition).Magnitude
		if distance < closestDistance then
			closestDistance = distance
			closestModel = model
		end
	end

	local returningResult = {closestModel, closestDistance}
	setmetatable(returningResult, {
		__tostring = function(t)
			return closestModel
		end,
	})

	return returningResult
end

-- Coin autocollect
task.spawn(
	function()
		while task.wait(0.1) do
			if not coinAutoCollect then continue end

			if getMap() then
				if getMap():FindFirstChild("CoinContainer") and #getMap():FindFirstChild("CoinContainer"):GetChildren() > 1 then
					local closestCoin = getClosestModelToPlayer(localplayer, getMap():FindFirstChild("CoinContainer"):GetChildren())
					if closestCoin then
						if not localplayer.Character:FindFirstChild("HumanoidRootPart") then continue end
						local distance = (localplayer.Character:FindFirstChild("HumanoidRootPart").Position - closestCoin:GetPivot().Position).Magnitude
						local toclosestcoin = ts:Create(localplayer.Character:FindFirstChild("HumanoidRootPart"), TweenInfo.new(distance*0.05, Enum.EasingStyle.Linear), {
							CFrame = closestCoin:GetPivot()
						})
						toclosestcoin:Play()
						toclosestcoin.Completed:Wait()
						task.wait(0.1)
						closestCoin:Destroy() -- so we wont try to get it anymore
						--localplayer.Character:MoveTo(Vector3.new(closestCoin:GetPivot().X, closestCoin:GetPivot().Y, closestCoin:GetPivot().Z))
						claimedCoins[closestCoin] = true
					end
				end
			end
		end
	end
)



local function getPredictedPosition(player, shootOffset)
	local usingBasicPred = not predictionAIEngine
	if predictionOngoing then
		fu.notification("Cancelling AI prediction, using basic prediction.")
		usingBasicPred = true
	end
	local ogplayer = player
	pcall(function()
		player = player.Character
		if not player.Character then fu.notification("No murderer to predict position.") return end
	end)
	local playerHRP = player:FindFirstChild("UpperTorso")
	local playerHum = player:FindFirstChild("Humanoid")
	if not playerHRP or not playerHum then
		return Vector3.new(0,0,0), "Could not find the player's HumanoidRootPart."
	end

	local playerPosition = playerHRP.Position


	if predictionAIEngine and not usingBasicPred and not predictionCooldown and getgenv().YARHMNetwork_predictPos then
		if (playerPosition - localplayer.Character:FindFirstChild("UpperTorso").Position).Magnitude > 20 then
			fu.notification("Calculating trajectory...")
			predictionCooldown = true
			predictionOngoing = true
			local predictedPosition = getgenv().YARHMNetwork_predictPos(ogplayer)
			predictionOngoing = false
			task.spawn(function()
				task.wait(5)
				predictionCooldown = false
			end)
			return predictedPosition
		else
			fu.notification("Murderer is too close for trajectory prediction. Reverting to basic prediction.")
		end
	elseif predictionAIEngine and not getgenv().YARHMNetwork.predictPos then
		fu.notification("YARHM AI Engine is not available. Reverting to basic prediction.")	
	end


	local velocity = Vector3.new()
	velocity = playerHRP.AssemblyLinearVelocity
	local playerMoveDirection = playerHum.MoveDirection
	local playerLookVec = playerHRP.CFrame.LookVector
	local yVelFactor = velocity.Y > 0 and -1 or 0.5
	local predictedPosition
	predictedPosition = playerHRP.Position + ((velocity * Vector3.new(0.75, 0.5, 0.75))) * (shootOffset / 15) +playerMoveDirection * shootOffset
	predictedPosition = predictedPosition * (((localplayer:GetNetworkPing() * 1000) * ((offsetToPingMult - 1) * 0.01)) + 1)
	-- failed so hard i had to revert back to v1.11 :sob:

	--predictedPosition = Vector3.new(predictedPositiomurdererHRP.Position + ((murdererVelocity * Vector3.new(0, 0.5, 0))) * (shootOffset / 15) + murderer.Character.Humanoid.MoveDirection * shootOffsetn.X, math.clamp(predictedPosition.Y, playerPosition.Y - 2, playerPosition.Y + 2), predictedPosition.Z)


	return predictedPosition
end




task.spawn(function()
	while task.wait(1) do
		if findSheriff() == localplayer and autoShooting then
			fu.notification("Auto-shooting started.")
			repeat
				task.wait(0.1)
				local murderer = findMurderer()
				if not murderer then fu.notification("No murderer.") continue end
				local murdererPosition = murderer.Character.HumanoidRootPart.Position
				local characterRootPart = localplayer.Character.HumanoidRootPart
				local rayDirection = murdererPosition - characterRootPart.Position

				local raycastParams = RaycastParams.new()
				raycastParams.FilterType = Enum.RaycastFilterType.Exclude
				raycastParams.FilterDescendantsInstances = {localplayer.Character}

				local hit = workspace:Raycast(characterRootPart.Position, rayDirection, raycastParams)
				if not hit or hit.Instance.Parent == murderer.Character then -- Check if nothing collides or if it collides with the murderer
					fu.notification("Auto-shooting!")
					if not localplayer.Character:FindFirstChild("Gun") then
						local hum = localplayer.Character:FindFirstChild("Humanoid")
						if localplayer.Backpack:FindFirstChild("Gun") then
							localplayer.Character:FindFirstChild("Humanoid"):EquipTool(localplayer.Backpack:FindFirstChild("Gun"))
						else
							fu.notification("You don't have the gun..?")
							return
						end
					end
					local murdererHRP = murderer.Character:FindFirstChild("HumanoidRootPart")
					if not murdererHRP then
						fu.notification("Could not find the murderer's HumanoidRootPart.")
						return
					end

					local predictedPosition = getPredictedPosition(murderer, shootOffset)

					local args = {
						[1] = 1,
						[2] = predictedPosition,
						[3] = "AH2"
					}


					localplayer.Character.Gun.KnifeLocal.CreateBeam.RemoteFunction:InvokeServer(unpack(args))



				end
			until findSheriff() ~= localplayer or not autoShooting
		end
	end
end)

table.insert(module, {
	Type = "Text",
	Args = {"ESPs"}
})


table.insert(module, {
	Type = "ButtonGrid",
	Toggleable = true,
	Args = {2, {
		Players = function()
			if playerESP then
				playerESP = false
				espcontainer:RemoveGroup("players")
			else
				playerESP = true
				if not findMurderer() or not findSheriff() then
					fu.notification("No roles yet. Waiting for roles...")
					repeat
						task.wait(1)
					until findSheriff() or findMurderer()
				end
				reloadESP()
			end
		end,

		Dropped_Gun = function()
			if gunDropESP then
				gunDropESP = false
				espcontainer:RemoveGroup("gun")
			else
				gunDropESP = true
				if not getMap() then return end
				if getMap():FindFirstChild("GunDrop") then
					espcontainer:Add(getMap():FindFirstChild("GunDrop"), {
						AccentColor    =  Color3.new(0.952941, 1, 0.0745098),
						ArrowShow        = true,
						ArrowMinDistance       = 999999,      
						ArrowSize         = UDim2.new(0,40,0,40),
						LabelText         = "Dropped gun!",
						ShowLabel         = true,
						GroupName         = "gun"
					})
					fu.notification("Gun has been dropped! Find a yellow highlight.")
				end

			end
		end,

		Traps = function()
			if trapDetection then
				trapDetection = false
				espcontainer:RemoveGroup("trap")
			else
				trapDetection = true
				for _, v in ipairs(workspace:GetDescendants()) do
					if v.Name == "Trap" and (v.Parent:IsA("Folder") or v.Parent:IsA("Model")) then
						v.Transparency = 0
						espcontainer:Add(v, {
							AccentColor    =  Color3.new(1, 0, 0),
							ArrowShow        = false,
							ShowLabel         = true,
							LabelText         = "Trap",
							GroupName         = "trap"
						})
					end
				end
			end
		end,
	}}
})

table.insert(module, {
	Type = "Toggle",
	Args = {"Hide my own ESP", function(Self, state)
		hideMeEsp = state
		reloadESP()
	end,}
})
table.insert(module, {
	Type = "Text",
	Args = {"Tools"}
})

local instakillshoot = false
table.insert(module, {
	Type = "Button",
	Args = {"Shoot murderer", function(Self)
		if findSheriff() ~= localplayer then 
			fu.notification("You're not sheriff/hero.") 
			return 
		end

		local murderer = findMurderer() or findSheriffThatsNotMe()
		if not murderer then
			fu.notification("No murderer (or sheriff) to shoot.")
			return
		end

		if not localplayer.Character:FindFirstChild("Gun") then
			local hum = localplayer.Character:FindFirstChild("Humanoid")
			if localplayer.Backpack:FindFirstChild("Gun") then
				hum:EquipTool(localplayer.Backpack:FindFirstChild("Gun"))
			else
				fu.notification("You don't have the gun..?")
				return
			end
		end

		local murdererHRP = murderer.Character:FindFirstChild("HumanoidRootPart")
		if not murdererHRP then
			fu.notification("Could not find the murderer's HumanoidRootPart.")
			return
		end

		local predictedPosition = getPredictedPosition(murderer, shootOffset)
	
		local args
		if instakillshoot then
			args = {
				CFrame.new(murdererHRP.Position + Vector3.new(0,1,0)), --laziest "anticheat" ive ever seen
				CFrame.new(murdererHRP.Position)
			}
		else
			args = {
				CFrame.new(localplayer.Character.RightHand.Position),
				CFrame.new(predictedPosition)
			}
		end
		localplayer.Character:WaitForChild("Gun"):WaitForChild("Shoot"):FireServer(unpack(args))

		--local args = {
		--	[1] = 1,
		--	[2] = predictedPosition,
		--	[3] = "AH2"
		--}


		--localplayer.Character.Gun.KnifeLocal.CreateBeam.RemoteFunction:InvokeServer(unpack(args))
	end,}
})

local spawnAtPlayer = false
local loopThrow = false
local function knifeThrow(silent)
	if findMurderer() ~= localplayer then 
		if silent then return end

		fu.notification("You're not murderer.") 
		return 
	end

	if not localplayer.Character:FindFirstChild("Knife") then
		local hum = localplayer.Character:FindFirstChild("Humanoid")
		if localplayer.Backpack:FindFirstChild("Knife") then
			hum:EquipTool(localplayer.Backpack:FindFirstChild("Knife"))
		else
			if silent then return end

			fu.notification("You don't have the knife..?")
			return
		end
	end

	local NearestPlayer = findNearestPlayer()

	if not NearestPlayer or not NearestPlayer.Character then
		if silent then return end

		fu.notification("Can't find a player!?")
		return
	end
	local nearestHRP = NearestPlayer.Character:FindFirstChild("HumanoidRootPart")
	if not nearestHRP then
		if silent then return end

		fu.notification("Can't find the player's pivot.")
	end

	-- nearestHRP.Anchored = true
	local argsThrowRemote = {
		CFrame.new(localplayer.Character.RightHand.Position),
		CFrame.new(getPredictedPosition(NearestPlayer, shootOffset + 1)),
	}

	if spawnAtPlayer then
		argsThrowRemote[1] = CFrame.new(nearestHRP.Position + (nearestHRP.CFrame.LookVector * 5))
	end
	-- task.spawn(function()
	--     task.wait(2)
	--     -- nearestHRP.Anchored = false
	-- end)
	localplayer.Character:WaitForChild("Knife"):WaitForChild("Events"):WaitForChild("KnifeThrown"):FireServer(unpack(argsThrowRemote))

	--localplayer.Character:WaitForChild("Knife"):WaitForChild("Throw"):FireServer(unpack(argsThrowRemote))
end




task.spawn(function()
	while task.wait(1.5) do
		if loopThrow then
			knifeThrow(true)
		end
	end
end)
table.insert(module, {
	Type = "Button",
	Args = {"Knife throw to closest (NEW)", function()
		knifeThrow()
	end}
})



table.insert(module, {
	Type = "Toggle",
	Args = {"Auto knife throw", function(Self, tog)
		loopThrow = tog
	end}
})


table.insert(module, {
	Type = "Button",
	Args = {"Delayed shoot murderer", function(Self)
		if findSheriff() ~= localplayer then 
			fu.notification("You're not sheriff/hero.") 
			return 
		end

		local murderer = findMurderer() or findSheriffThatsNotMe()
		if not murderer then
			fu.notification("No murderer (or sheriff) to shoot.")
			return
		end

		if not localplayer.Character:FindFirstChild("Gun") then
			local hum = localplayer.Character:FindFirstChild("Humanoid")
			if localplayer.Backpack:FindFirstChild("Gun") then
				hum:EquipTool(localplayer.Backpack:FindFirstChild("Gun"))
			else
				fu.notification("You don't have the gun..?")
				return
			end
		end

		local murdererHRP = murderer.Character:FindFirstChild("HumanoidRootPart")
		if not murdererHRP then
			fu.notification("Could not find the murderer's HumanoidRootPart.")
			return
		end

		fu.notification("Waiting for murderer to be in view...")
		rs.Stepped:Connect(function()
			-- shoot a ray from player to murderer
			local origin = localplayer.Character.HumanoidRootPart.Position
			local direction = (Vector3.new(murdererHRP.Position.X, origin.Y, murdererHRP.Position.Z) - origin).unit * 1000
			local params = RaycastParams.new()

			local raycastResult = workspace:Raycast(origin, direction, params)
			if raycastResult then
				if raycastResult.Instance == murdererHRP then
					local predictedPosition = getPredictedPosition(murderer, shootOffset)

					local args = {
						[1] = 1,
						[2] = predictedPosition,
						[3] = "AH2"
					}


					localplayer.Character.Gun.KnifeLocal.CreateBeam.RemoteFunction:InvokeServer(unpack(args))
				end
			end
		end)


	end,}
})

-- table.insert(module, {
-- 	Type = "Toggle",
-- 	Args = {"Use AI Prediction Engine", function(Self, state)
-- 		predictionAIEngine = state
-- 	end,}
-- })



table.insert(module, {
	Type = "Input",
	Args = {"Shoot position offset", "Set", function(Self, text)
		if not tonumber(text) then fu.notification("Not a valid number.") return end

		if tonumber(text) > 5 then
			fu.notification("An offset with a multiplier of 5 might not at all shoot the murderer!")
		end
		if tonumber(text) < 0 then
			fu.notification("An offset with a negative multiplier will make a shot BEHIND the murderer's walk direction.")
		end
		shootOffset = tonumber(text)
		fu.notification("Offset has been set.")
	end,}
})

table.insert(module, {
	Type = "Input",
	Args = {"Offset-to-ping multiplier", "Set", function(Self, text)
		if not tonumber(text) then fu.notification("Not a valid number.") return end

		if tonumber(text) > 5 then
			fu.notification("An offset with a multiplier of 5 might not at all shoot the murderer!")
		end
		if tonumber(text) < 0 then
			fu.notification("An offset with a negative multiplier will make a shot BEHIND the murderer's walk direction.")
		end
		offsetToPingMult = tonumber(text)
		fu.notification("Offset has been set.")
	end,}
})

table.insert(module, {
	Type = "Text",
	Args = {"Shoot offset re-aims the gun/knife shoot/throw to the character's predicted position. Recommended is 2.8"}
})

table.insert(module, {
	Type = "Text",
	Args = {"Offset-to-ping multiplier allows the offset to change dynamically with latency/ping. The default is 1 (aka no adjustment)"}
})



--table.insert(module, {
--	Type = "ButtonGrid",
--	Toggleable = true,
--	Args = {1, {
--		--Coins_Magnet = function()
--		--	coinAutoCollect = not coinAutoCollect
--		--	if coinAutoCollect then
--		--		fu.notification("Coins magnet is currently buggy right now. Use at your own risk.")
--		--	end
--		--end,
--		Auto_Shoot_murderer = function()
--			autoShooting = not autoShooting
--			if findSheriff() == localplayer and autoShooting then
--				fu.notification("Auto-shooting started.")
--				repeat
--					task.wait(0.1)
--					local murderer = findMurderer() or findSheriffThatsNotMe()
--					if not murderer then warn("[YARHM] > MM2 Autoshoot - No murderer.") continue end
--					local murdererPosition = murderer.Character.HumanoidRootPart.Position
--					local characterRootPart = localplayer.Character.HumanoidRootPart
--					local rayDirection = (murdererPosition - characterRootPart.Position).Unit * 50

--					local raycastParams = RaycastParams.new()
--					raycastParams.FilterType = Enum.RaycastFilterType.Exclude
--					raycastParams.FilterDescendantsInstances = {localplayer.Character}

--					local hit = workspace:Raycast(characterRootPart.Position, rayDirection, raycastParams)
--					if not hit or hit.Instance.Parent == murderer.Character then -- Check if nothing collides or if it collides with the murderer
--						fu.notification("Auto-shooting!")
--						if not localplayer.Character:FindFirstChild("Gun") then
--							local hum = localplayer.Character:FindFirstChild("Humanoid")
--							if localplayer.Backpack:FindFirstChild("Gun") then
--								localplayer.Character:FindFirstChild("Humanoid"):EquipTool(localplayer.Backpack:FindFirstChild("Gun"))
--							else
--								fu.notification("You don't have the gun..?")
--								return
--							end
--						end
--						local murdererHRP = murderer.Character:FindFirstChild("HumanoidRootPart")
--						if not murdererHRP then
--							fu.notification("Could not find the murderer's HumanoidRootPart.")
--							return
--						end
--						local murdererVelocity = murdererHRP.AssemblyLinearVelocity
--						local predictedPosition = murdererHRP.Position + (murdererVelocity * Vector3.new(1, 0.5, 1)) * (shootOffset / 15)

--						local args = {
--							[1] = 1,
--							[2] = predictedPosition,
--							[3] = "AH2"
--						}


--						localplayer.Character.Gun.KnifeLocal.CreateBeam.RemoteFunction:InvokeServer(unpack(args))
--					end
--				until not autoShooting
--			end
--		end,
--	}}
--})

local function secondsToMinutes(seconds)
	if seconds == -1 then return "" end
	local minutes = math.floor(seconds / 60)
	local remainingSeconds = seconds % 60
	return string.format("%dm %ds", minutes, remainingSeconds)
end
local timertask = nil
local timertext = nil
table.insert(module, {
	Type = "Toggle",
	Args = {"Round timer", function(Self, state)
		if state then
			timertext = Instance.new("TextLabel")
			timertext.Parent = script.Parent
			timertext.BackgroundTransparency = 1
			timertext.TextColor3 = Color3.fromRGB(255, 255, 255)
			timertext.TextScaled = true
			timertext.AnchorPoint = Vector2.new(0.5, 0.5)

			timertext.Position = UDim2.fromScale(0.5, 0.15)
			timertext.Size = UDim2.fromOffset(200, 35)

			timertext.Font = Enum.Font.Montserrat

			timertask = task.spawn(function()
				while task.wait(0.5) do
					local timeLeft = game.Workspace:FindFirstChild("RoundTimerPart"):GetAttribute("Time")
					timertext.Text = secondsToMinutes(timeLeft)
				end
			end)
		else
			if timertext then
				timertext:Destroy()
			end
			task.cancel(timertask)
		end
	end,}
})

table.insert(module, {Type="Text", Args={""}})

table.insert(module, {
	Type = "Text",
	Args = {"<font color='#FF0000'>Detectables</font>"}
})

table.insert(module, {
	Type = "Toggle",
	Args = {"Instakill murderer as sheriff", function(Self, tog)
		instakillshoot = tog
	end}
})

table.insert(module, {
	Type = "Toggle",
	Args = {"Spawn knife throw near player", function(Self, tog)
		spawnAtPlayer = tog
	end}
})

table.insert(module, {
	Type = "Button",
	Args = {"Send Sheriff and Murderer names into chat", function(Self)
		local textchannels = game:GetService("TextChatService"):WaitForChild("TextChannels"):GetChildren()
		for _, textchannel in ipairs(textchannels) do
			if textchannel.Name == "RBXSystem" then continue end
			local murd = findMurderer()
			local sher = findSheriff()

			local murdName = "-"
			local sherName = "-"
			if murd then murdName = murd.Name end
			if sher then sherName = sher.Name end
			local message = string.format([[Murderer: %s |
	Sheriff: %s |
	<<YARHM>>]], murdName, sherName)
			textchannel:SendAsync(message)
		end
	end,}
})

table.insert(module, {
	Type = "ButtonGrid",
	Args = {2, {
		Teleport_to_lobby = function(Self)
			local lobby = workspace:FindFirstChild("Lobby") 
			if lobby then
				localplayer.Character:MoveTo(lobby.Spawns:FindFirstChildWhichIsA("SpawnLocation").Position)
			end
			--localplayer.Character:MoveTo(Vector3.new(-350, 522, -4))
		end,

		Teleport_to_map = function(Self)
			local spawnsFolder = getMap():FindFirstChild("Spawns")
			if spawnsFolder then
				local spawns = spawnsFolder:GetChildren()
				local randomSpawn = spawns[math.random(1, #spawns)]
				localplayer.Character:MoveTo(randomSpawn.Position)
			else
				fu.notification("No map to teleport to.")
			end
		end,
	}}
}) 

table.insert(module, {
	Type = "ButtonGrid",
	Args = {2, {
		Fling_Sheriff = function()
			if not findSheriff() then
				fu.notification("No sheriff/hero to fling.")
				return
			end
			miniFling(findSheriff())
		end,

		Fling_Murderer = function()
			if not findMurderer() then
				fu.notification("No murderer to fling.")
				return
			end
			miniFling(findMurderer())
		end,
	}}
})

table.insert(module, {
	Type = "ButtonGrid",
	Args = {2, {
		Copy_murderer_username = function()
			if not findMurderer() then
				fu.notification("No murderer to copy.")
				return
			end
			if setclipboard then setclipboard(findMurderer().Name) end
			fu.notification("Copied to clipboard.")
		end,

		Copy_sheriff_username = function()
			if not findSheriff() then
				fu.notification("No sheriff/hero to copy.")
				return
			end
			if setclipboard then setclipboard(findSheriff().Name) end
			fu.notification("Copied to clipboard.")
		end,
	}}
})


table.insert(module, {
	Type = "Button",
	Args = {"Teleport to dropped gun", function(Self)
		if not getMap():FindFirstChild("GunDrop") then fu.notification("No dropped gun to be teleported to.") return end
		local previousPosition = localplayer.Character:GetPivot()
		localplayer.Character:PivotTo(getMap():FindFirstChild("GunDrop"):GetPivot())
		localplayer.Backpack.ChildAdded:Wait()
		localplayer.Character:PivotTo(previousPosition)
	end,}
})

table.insert(module, {
	Type = "Toggle",
	Args = {"Automatically get gun on drop", function(Self, state)
		autoGetDroppedGun = state
	end,}
})

local ignoreknifethrow = false
game.Workspace.ChildAdded:Connect(function(chi)
	if chi.Name == "ThrowingKnife" and ignoreknifethrow then
		chi:Destroy()
	end
end)

table.insert(module, {
	Type = "Toggle",
	Args = {"Ignore knife throws (doesn't work)", function(Self, state)
		ignoreknifethrow = state
	end,}
})



table.insert(module, {
	Type = "Button",
	Args = {"God mode (Very, VERY UNSTABLE)", function(Self) -- Credits to EdgeIY, Infinite Yield
		local Cam = workspace.CurrentCamera
		local Pos, Char = Cam.CFrame, localplayer.Character
		local Human = Char and Char.FindFirstChildWhichIsA(Char, "Humanoid")
		local nHuman = Human.Clone(Human)
		nHuman.Parent, localplayer.Character = Char, nil
		nHuman.SetStateEnabled(nHuman, 15, false)
		nHuman.SetStateEnabled(nHuman, 1, false)
		nHuman.SetStateEnabled(nHuman, 0, false)
		nHuman.BreakJointsOnDeath, Human = true, Human.Destroy(Human)
		localplayer.Character, Cam.CameraSubject, Cam.CFrame = Char, nHuman, wait() and Pos
		nHuman.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
		local Script = Char.FindFirstChild(Char, "Animate")
		if Script then
			Script.Disabled = true
			wait()
			Script.Disabled = false
		end
		nHuman.Health = nHuman.MaxHealth
	end,}
})




table.insert(module, {
	Type = "Button",
	Args = {"Kill closest player as murderer", function()
		if findMurderer() ~= localplayer then fu.notification("You're not murderer.") return end

		if not localplayer.Character:FindFirstChild("Knife") then
			local hum = localplayer.Character:FindFirstChild("Humanoid")
			if localplayer.Backpack:FindFirstChild("Knife") then
				localplayer.Character:FindFirstChild("Humanoid"):EquipTool(localplayer.Backpack:FindFirstChild("Knife"))
			else
				fu.notification("You don't have the knife..?")
				return
			end
		end

		local NearestPlayer = findNearestPlayer()

		if not NearestPlayer or not NearestPlayer.Character then
			fu.notification("Can't find a player!?")
			return
		end
		local nearestHRP = NearestPlayer.Character:FindFirstChild("HumanoidRootPart")
		if not nearestHRP then
			fu.notification("Can't find the player's pivot.")
		end

		if not localplayer.Character:FindFirstChild("HumanoidRootPart") then fu.notification("You're not a valid character.") return end
		if not simulateKnifeThrow then
			nearestHRP.Anchored = true
			nearestHRP.CFrame = localplayer.Character:FindFirstChild("HumanoidRootPart").CFrame + localplayer.Character:FindFirstChild("HumanoidRootPart").CFrame.LookVector * 2
			task.wait(0.1)
			local args = {
				[1] = "Slash"
			}

			localplayer.Character.Knife.Stab:FireServer(unpack(args))
			return
		else
			local lpknife = localplayer.Character:FindFirstChild("Knife")
			if not lpknife then return end

			local raycastParams = RaycastParams.new()
			raycastParams.FilterType = Enum.RaycastFilterType.Exclude
			raycastParams.FilterDescendantsInstances = {localplayer.Character}
			local rayResult = workspace:Raycast(lpknife:GetPivot().Position, (nearestHRP.Position - localplayer.Character:FindFirstChild("HumanoidRootPart").Position).Unit * 350, raycastParams)
			local toThrow = nearestHRP.Position
			--if rayResult then
			--	toThrow = rayResult.Position
			--end
			--if math.random(0, 10) == 5 then -- idk what the fuk im doing
			--	toThrow = nearestHRP.Position
			--end
			local args = {
				[1] = lpknife:GetPivot(), 
				[2] = toThrow
			}

			localplayer.Character.Knife.Throw:FireServer(unpack(args))
			return
		end


	end,}
})

-- table.insert(module, {
-- 	Type = "Toggle",
-- 	Args = {"Simulate knife throw for killing nearest", function(Self, state)
-- 		simulateKnifeThrow = state
-- 		if state then
-- 			fu.notification("Simulating a knife throw can make you look legitimate. However, note that it's less reliable and may miss the target.")
-- 		end
-- 	end,}
-- })

local killAuraCon = nil

table.insert(module, {
	Type = "Toggle",
	Args = {"Murderer kill aura", function(Self, state)
		if state then
			if killAuraCon then killAuraCon:Disconnect() end
		else
			killAuraCon = game:GetService("RunService").Heartbeat:Connect(function()
				for _, player in ipairs(game.Players:GetPlayers()) do
					if player.Character and player.Character:FindFirstChild("HumanoidRootPart") and player ~= localplayer then
						local hrp = player.Character:FindFirstChild("HumanoidRootPart")
						if (hrp.Position - localplayer.Character:FindFirstChild("HumanoidRootPart").Position).Magnitude < 7 then
							hrp.Anchored = true
							hrp.CFrame = localplayer.Character:FindFirstChild("HumanoidRootPart").CFrame + localplayer.Character:FindFirstChild("HumanoidRootPart").CFrame.LookVector * 2

							task.wait(0.1)
							local args = {
								[1] = "Slash"
							}

							localplayer.Character.Knife.Stab:FireServer(unpack(args))
							return	
						end
					end
				end
			end)
		end
	end,}
})

table.insert(module, {
	Type = "Button",
	Args = {"Kill EVERYONE as murderer", function()
		if findMurderer() ~= localplayer then fu.notification("You're not murderer.") return end

		if not localplayer.Character:FindFirstChild("Knife") then
			local hum = localplayer.Character:FindFirstChild("Humanoid")
			if localplayer.Backpack:FindFirstChild("Knife") then
				localplayer.Character:FindFirstChild("Humanoid"):EquipTool(localplayer.Backpack:FindFirstChild("Knife"))
			else
				fu.notification("You don't have the knife..?")
				return
			end
		end

		for _, player in ipairs(game.Players:GetPlayers()) do
			if player.Character and player.Character:FindFirstChild("HumanoidRootPart") and player ~= localplayer then
				player.Character:FindFirstChild("HumanoidRootPart").Anchored = true
				player.Character:FindFirstChild("HumanoidRootPart").CFrame = localplayer.Character:FindFirstChild("HumanoidRootPart").CFrame + localplayer.Character:FindFirstChild("HumanoidRootPart").CFrame.LookVector * 1 

			end	
		end

		local args = {
			[1] = "Slash"
		}
		localplayer.Character.Knife.Stab:FireServer(unpack(args))
	end,}
})

--table.insert(module, {
--	Type = "Text",
--	Args = {"Coin farming"}
--})


--local Players = game:GetService("Players")
--local RunService = game:GetService("RunService")

--local coinFarming = false
--local coinFarmConnection = nil
--local coinCollected = 0
--local coinBag = 0
--local coinLimit = 50
--local coinBlacklists = {}

--game.ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("Gameplay"):WaitForChild("CoinCollected").OnClientEvent:Connect(function(arg1, arg2, arg3)
--	local amount = tonumber(arg1) or tonumber(arg2)
--	local limit = tonumber(arg2) or tonumber(arg3)
--	if amount then coinBag = amount end
--	if limit then coinLimit = limit end
--end)

--local FARM_SPEED = 30

--local function isPlayerInLobby()
--	local coinFolder = workspace:FindFirstChild("CoinContainer", true) or workspace:FindFirstChild("CoinVisuals", true) or workspace:FindFirstChild("Coins", true)
--	if not coinFolder then return true end

--	local lobby = workspace:FindFirstChild("Lobby")
--	if lobby and game.Players.LocalPlayer.Character and game.Players.LocalPlayer.Character:FindFirstChild("HumanoidRootPart") then
--		local dist = (game.Players.LocalPlayer.Character.HumanoidRootPart.Position - lobby:GetPivot().Position).Magnitude
--		if dist < 200 then return true end
--	end
--	return false
--end

--local function getNearestCoin(hrp)
--	local container = workspace:FindFirstChild("CoinContainer", true) or workspace:FindFirstChild("CoinVisuals", true) or workspace:FindFirstChild("Coins", true)
--	if not container then return nil end

--	local nearest, minDist = nil, math.huge
--	for _, coin in ipairs(container:GetChildren()) do
--		if coin:IsA("BasePart") and not coinBlacklists[coin] and (coin.Name == "Coin_Server" or coin:FindFirstChildWhichIsA("TouchTransmitter")) then
--			local visual = coin:FindFirstChild("CoinVisual")
--			if not visual or visual.Transparency == 0 then
--				local dist = (hrp.Position - coin.Position).Magnitude
--				if dist < minDist then
--					minDist = dist
--					nearest = coin
--				end
--			end
--		end
--	end
--	return nearest
--end

--local function startCoinFarm()
--	if coinFarming then fu.notification("Already coin farming.") return end

--	coinFarming = true

--	coinFarmConnection = RunService.Heartbeat:Connect(function()
--		local char = Players.LocalPlayer.Character
--		local hrp = char and char:FindFirstChild("HumanoidRootPart")
--		local hum = char and char:FindFirstChild("Humanoid")

--		if not hrp or not hum or hum.Health <= 0 then return end 

--		if isPlayerInLobby() then 
--			coinBag = 0
--			coinBlacklists = {}
--			hrp.Velocity = Vector3.zero
--			fu.dialog("Coin farming | IN LOBBY", `{coinCollected} coins collected.`, {})
--			return 
--		end

--		if coinBag >= coinLimit then
--			hrp.Velocity = Vector3.zero
--			fu.dialog("Coin farming | COIN MAX", `{coinCollected} coins collected.`, {})
--			return
--		end

--		local target = getNearestCoin(hrp)

--		if target then
--			for _, part in ipairs(char:GetDescendants()) do
--				if part:IsA("BasePart") then part.CanCollide = false end
--			end

--			local direction = (target.Position - hrp.Position).Unit
--			hrp.Velocity = direction * FARM_SPEED
--			hrp.CFrame = CFrame.new(hrp.Position, target.Position)

--			local distance = (target.Position - hrp.Position).Magnitude
--			if distance < 3 then
--				local touch = target:FindFirstChildWhichIsA("TouchTransmitter", true) or target
--				if firetouchinterest then
--					firetouchinterest(hrp, touch.Parent or touch, 0)

--					task.spawn(function()
--						task.wait()
--						firetouchinterest(hrp, touch.Parent or touch, 1)
--					end)
--				end

--				coinCollected += 1
--				coinBlacklists[target] = true
--			end
--		else
--			hrp.Velocity = Vector3.zero
--		end

--		fu.dialog("Coin farming", `{coinBag} / {coinLimit} in bag. Total: {coinCollected}`, {})
--	end)
--end

--table.insert(module, {
--	Type = "Button",
--	Args = {"Start coin farming", function()
--		startCoinFarm()
--	end,}
--})

--table.insert(module, {
--	Type = "Button",
--	Args = {"Stop coin farming", function()
--		if not coinFarming then fu.notification("You're not coin farming.") return end
--		fu.notification("Stopped coin farming. Collected " .. coinCollected .. " coins.")

--		coinFarming = false
--		if coinFarmConnection then 
--			coinFarmConnection:Disconnect() 
--			coinFarmConnection = nil 
--		end

--		coinCollected = 0
--		coinBlacklists = {}
--		coinBag = 0
--		fu.closedialog()

--		local char = game.Players.LocalPlayer.Character
--		if char then
--			for _, part in ipairs(char:GetDescendants()) do
--				if part:IsA("BasePart") then part.CanCollide = true end
--			end
--			local hrp = char:FindFirstChild("HumanoidRootPart")
--			if hrp then hrp.Velocity = Vector3.zero end
--		end
--	end,}
--})

-- no i give up im srry this ass

-- any smarties wanna fixthis ass code please do


table.insert(module, {
	Type = "Text",
	Args = {"Fun"}
})

table.insert(module, {
	Type = "Button",
	Args = {"Hold everyone hostage", function()
		if findMurderer() ~= localplayer then fu.notification("You're not murderer. This'll only be useful if you're the murderer.") return end

		for _, player in ipairs(game.Players:GetPlayers()) do
			if player.Character and player.Character:FindFirstChild("HumanoidRootPart") and player ~= localplayer then
				player.Character:FindFirstChild("HumanoidRootPart").Anchored = true
				player.Character:FindFirstChild("HumanoidRootPart").CFrame = localplayer.Character:FindFirstChild("HumanoidRootPart").CFrame + localplayer.Character:FindFirstChild("HumanoidRootPart").CFrame.LookVector * 5
			end	
		end

		fu.notification("Placed every single player in a single point. Kill everyone at once once you decide to.")
	end,}
})

MM2Module = module

-- ============================================================
-- Standalone UI
-- ============================================================

do
    local gui = Instance.new("ScreenGui")
    gui.Name = "YARHM_MM2_Standalone"
    gui.ResetOnSpawn = false
    gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
    gui.Parent = CoreGui

    local main = Instance.new("Frame")
    main.Size = UDim2.fromOffset(440, 560)
    main.Position = UDim2.new(0.5, -220, 0.5, -280)
    main.BackgroundColor3 = Color3.fromRGB(18, 18, 22)
    main.BorderSizePixel = 0
    main.Parent = gui

    local corner = Instance.new("UICorner", main)
    corner.CornerRadius = UDim.new(0, 10)

    local stroke = Instance.new("UIStroke", main)
    stroke.Color = Color3.fromRGB(70, 70, 80)
    stroke.Thickness = 1

    local top = Instance.new("Frame")
    top.Size = UDim2.new(1, 0, 0, 48)
    top.BackgroundTransparency = 1
    top.Parent = main

    local title = Instance.new("TextLabel")
    title.BackgroundTransparency = 1
    title.Position = UDim2.fromOffset(16, 5)
    title.Size = UDim2.new(1, -60, 0, 22)
    title.Text = "Murder Mystery 2"
    title.TextColor3 = Color3.new(1,1,1)
    title.Font = Enum.Font.GothamBold
    title.TextSize = 18
    title.TextXAlignment = Enum.TextXAlignment.Left
    title.Parent = top

    local subtitle = Instance.new("TextLabel")
    subtitle.BackgroundTransparency = 1
    subtitle.Position = UDim2.fromOffset(16, 27)
    subtitle.Size = UDim2.new(1, -60, 0, 16)
    subtitle.Text = "YARHM standalone module"
    subtitle.TextColor3 = Color3.fromRGB(150,150,160)
    subtitle.Font = Enum.Font.Gotham
    subtitle.TextSize = 11
    subtitle.TextXAlignment = Enum.TextXAlignment.Left
    subtitle.Parent = top

    local close = Instance.new("TextButton")
    close.Size = UDim2.fromOffset(34, 30)
    close.Position = UDim2.new(1, -42, 0, 9)
    close.BackgroundTransparency = 1
    close.Text = "×"
    close.TextColor3 = Color3.new(1,1,1)
    close.Font = Enum.Font.GothamBold
    close.TextSize = 24
    close.Parent = top
    close.MouseButton1Click:Connect(function()
        gui:Destroy()
    end)

    -- Dragging
    do
        local dragging, dragStart, startPos
        top.InputBegan:Connect(function(input)
            if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
                dragging = true
                dragStart = input.Position
                startPos = main.Position
                input.Changed:Connect(function()
                    if input.UserInputState == Enum.UserInputState.End then
                        dragging = false
                    end
                end)
            end
        end)
        game:GetService("UserInputService").InputChanged:Connect(function(input)
            if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
                local delta = input.Position - dragStart
                main.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + delta.X, startPos.Y.Scale, startPos.Y.Offset + delta.Y)
            end
        end)
    end

    local scroll = Instance.new("ScrollingFrame")
    scroll.Position = UDim2.fromOffset(10, 54)
    scroll.Size = UDim2.new(1, -20, 1, -64)
    scroll.BackgroundTransparency = 1
    scroll.BorderSizePixel = 0
    scroll.ScrollBarThickness = 4
    scroll.CanvasSize = UDim2.new()
    scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
    scroll.Parent = main

    local list = Instance.new("UIListLayout")
    list.Padding = UDim.new(0, 7)
    list.SortOrder = Enum.SortOrder.LayoutOrder
    list.Parent = scroll

    local padding = Instance.new("UIPadding")
    padding.PaddingBottom = UDim.new(0, 12)
    padding.Parent = scroll

    local notifyHolder = Instance.new("Frame")
    notifyHolder.Size = UDim2.fromOffset(330, 250)
    notifyHolder.Position = UDim2.new(1, -340, 1, -260)
    notifyHolder.BackgroundTransparency = 1
    notifyHolder.Parent = gui

    local notifyList = Instance.new("UIListLayout")
    notifyList.VerticalAlignment = Enum.VerticalAlignment.Bottom
    notifyList.HorizontalAlignment = Enum.HorizontalAlignment.Right
    notifyList.Padding = UDim.new(0, 6)
    notifyList.Parent = notifyHolder

    local function notify(text)
        local box = Instance.new("TextLabel")
        box.Size = UDim2.fromOffset(320, 38)
        box.BackgroundColor3 = Color3.fromRGB(25,25,30)
        box.TextColor3 = Color3.new(1,1,1)
        box.Text = tostring(text)
        box.Font = Enum.Font.Gotham
        box.TextSize = 12
        box.TextWrapped = true
        box.Parent = notifyHolder
        Instance.new("UICorner", box).CornerRadius = UDim.new(0, 7)
        task.delay(3, function()
            if box.Parent then
                box:Destroy()
            end
        end)
    end

    local dialogFrame
    local function closeDialog()
        if dialogFrame then
            dialogFrame:Destroy()
            dialogFrame = nil
        end
    end

    local function openDialog(dialogTitle, text, buttons)
        closeDialog()
        dialogFrame = Instance.new("Frame")
        dialogFrame.Size = UDim2.fromOffset(360, 180)
        dialogFrame.Position = UDim2.new(0.5, -180, 0.5, -90)
        dialogFrame.BackgroundColor3 = Color3.fromRGB(24,24,29)
        dialogFrame.ZIndex = 100
        dialogFrame.Parent = gui
        Instance.new("UICorner", dialogFrame).CornerRadius = UDim.new(0, 9)

        local dt = Instance.new("TextLabel")
        dt.BackgroundTransparency = 1
        dt.Position = UDim2.fromOffset(16, 12)
        dt.Size = UDim2.new(1, -32, 0, 25)
        dt.Text = tostring(dialogTitle)
        dt.TextColor3 = Color3.new(1,1,1)
        dt.Font = Enum.Font.GothamBold
        dt.TextSize = 17
        dt.TextXAlignment = Enum.TextXAlignment.Left
        dt.ZIndex = 101
        dt.Parent = dialogFrame

        local msg = Instance.new("TextLabel")
        msg.BackgroundTransparency = 1
        msg.Position = UDim2.fromOffset(16, 45)
        msg.Size = UDim2.new(1, -32, 0, 70)
        msg.Text = tostring(text)
        msg.TextColor3 = Color3.fromRGB(190,190,200)
        msg.Font = Enum.Font.Gotham
        msg.TextSize = 12
        msg.TextWrapped = true
        msg.ZIndex = 101
        msg.Parent = dialogFrame

        for i, buttonText in ipairs(buttons or {"OK"}) do
            local b = Instance.new("TextButton")
            b.Size = UDim2.fromOffset(150, 34)
            b.Position = UDim2.new(0, 16 + (i-1)*158, 1, -48)
            b.BackgroundColor3 = Color3.fromRGB(45,45,55)
            b.TextColor3 = Color3.new(1,1,1)
            b.Text = tostring(buttonText)
            b.Font = Enum.Font.GothamSemibold
            b.TextSize = 12
            b.ZIndex = 101
            b.Parent = dialogFrame
            Instance.new("UICorner", b).CornerRadius = UDim.new(0, 6)
            b.MouseButton1Click:Connect(function()
                -- The original compatibility function waits on this event.
                local result = tostring(buttonText)
                -- Store the result on the compatibility layer.
                MM2Standalone._dialogResult = result
                MM2Standalone._dialogEvent:Fire(result)
                closeDialog()
            end)
        end
    end

    -- Bridge dialog state.
    MM2Standalone._dialogResult = nil
    MM2Standalone._dialogEvent = Instance.new("BindableEvent")
    local oldDialog = MM2Standalone.FUNCTIONS.dialog
    MM2Standalone.FUNCTIONS.dialog = function(titleText, messageText, buttons)
        MM2Standalone._dialogResult = nil
        openDialog(titleText, messageText, buttons)
    end
    MM2Standalone.FUNCTIONS.waitfordialog = function()
        if MM2Standalone._dialogResult ~= nil then
            return MM2Standalone._dialogResult
        end
        return MM2Standalone._dialogEvent.Event:Wait()
    end
    MM2Standalone.FUNCTIONS.closedialog = closeDialog

    MM2Standalone.UI = {
        notify = notify,
        dialog = openDialog,
        closeDialog = closeDialog,
        rebuild = function() end
    }

    local function addSection(text)
        local l = Instance.new("TextLabel")
        l.BackgroundTransparency = 1
        l.Size = UDim2.new(1, -4, 0, 25)
        l.Text = text:gsub("<.->", "")
        l.TextColor3 = text:find("FF0000") and Color3.fromRGB(255,80,80) or Color3.fromRGB(220,220,230)
        l.Font = Enum.Font.GothamBold
        l.TextSize = 14
        l.TextXAlignment = Enum.TextXAlignment.Left
        l.Parent = scroll
    end

    local function addButton(text, callback)
        local b = Instance.new("TextButton")
        b.Size = UDim2.new(1, -4, 0, 36)
        b.BackgroundColor3 = Color3.fromRGB(34,34,41)
        b.TextColor3 = Color3.new(1,1,1)
        b.Text = text
        b.Font = Enum.Font.GothamSemibold
        b.TextSize = 12
        b.TextWrapped = true
        b.Parent = scroll
        Instance.new("UICorner", b).CornerRadius = UDim.new(0, 6)
        b.MouseButton1Click:Connect(function()
            task.spawn(function()
                local ok, err = pcall(callback)
                if not ok then notify("Error: "..tostring(err)) end
            end)
        end)
    end

    local function addToggle(text, callback)
        local b = Instance.new("TextButton")
        b.Size = UDim2.new(1, -4, 0, 36)
        b.BackgroundColor3 = Color3.fromRGB(34,34,41)
        b.TextColor3 = Color3.new(1,1,1)
        b.Text = "○  "..text
        b.Font = Enum.Font.GothamSemibold
        b.TextSize = 12
        b.TextXAlignment = Enum.TextXAlignment.Left
        b.Parent = scroll
        Instance.new("UICorner", b).CornerRadius = UDim.new(0, 6)
        local state = false
        b.MouseButton1Click:Connect(function()
            state = not state
            b.Text = (state and "●  " or "○  ")..text
            task.spawn(function()
                local ok, err = pcall(callback, b, state)
                if not ok then notify("Error: "..tostring(err)) end
            end)
        end)
    end

    local function addInput(text, callback)
        local holder = Instance.new("Frame")
        holder.Size = UDim2.new(1, -4, 0, 62)
        holder.BackgroundColor3 = Color3.fromRGB(30,30,36)
        holder.Parent = scroll
        Instance.new("UICorner", holder).CornerRadius = UDim.new(0, 6)

        local label = Instance.new("TextLabel")
        label.BackgroundTransparency = 1
        label.Position = UDim2.fromOffset(10, 5)
        label.Size = UDim2.new(1, -20, 0, 20)
        label.Text = text
        label.TextColor3 = Color3.new(1,1,1)
        label.Font = Enum.Font.GothamSemibold
        label.TextSize = 11
        label.TextXAlignment = Enum.TextXAlignment.Left
        label.Parent = holder

        local box = Instance.new("TextBox")
        box.Position = UDim2.fromOffset(10, 29)
        box.Size = UDim2.new(1, -90, 0, 25)
        box.BackgroundColor3 = Color3.fromRGB(20,20,25)
        box.TextColor3 = Color3.new(1,1,1)
        box.PlaceholderText = "Enter value"
        box.Text = ""
        box.Font = Enum.Font.Gotham
        box.TextSize = 11
        box.ClearTextOnFocus = false
        box.Parent = holder
        Instance.new("UICorner", box).CornerRadius = UDim.new(0, 5)

        local set = Instance.new("TextButton")
        set.Position = UDim2.new(1, -72, 0, 29)
        set.Size = UDim2.fromOffset(62, 25)
        set.BackgroundColor3 = Color3.fromRGB(48,48,60)
        set.Text = "Set"
        set.TextColor3 = Color3.new(1,1,1)
        set.Font = Enum.Font.GothamBold
        set.TextSize = 11
        set.Parent = holder
        Instance.new("UICorner", set).CornerRadius = UDim.new(0, 5)
        set.MouseButton1Click:Connect(function()
            task.spawn(function()
                local ok, err = pcall(callback, set, box.Text)
                if not ok then notify("Error: "..tostring(err)) end
            end)
        end)
    end

    local function addGrid(args)
        local cols = tonumber(args[1]) or 2
        local funcs = args[2] or {}
        local holder = Instance.new("Frame")
        holder.Size = UDim2.new(1, -4, 0, math.max(36, math.ceil((function()
            local n=0 for _ in pairs(funcs) do n+=1 end return n
        end)()/cols)*36 + 6))
        holder.BackgroundTransparency = 1
        holder.Parent = scroll

        local grid = Instance.new("UIGridLayout")
        grid.CellPadding = UDim2.fromOffset(6,6)
        grid.CellSize = UDim2.new(1/cols, -8, 0, 34)
        grid.Parent = holder

        for name, callback in pairs(funcs) do
            local b = Instance.new("TextButton")
            b.BackgroundColor3 = Color3.fromRGB(34,34,41)
            b.TextColor3 = Color3.new(1,1,1)
            b.Text = tostring(name):gsub("_", " ")
            b.Font = Enum.Font.GothamSemibold
            b.TextSize = 11
            b.TextWrapped = true
            b.Parent = holder
            Instance.new("UICorner", b).CornerRadius = UDim.new(0, 6)
            b.MouseButton1Click:Connect(function()
                task.spawn(function()
                    local ok, err = pcall(callback)
                    if not ok then notify("Error: "..tostring(err)) end
                end)
            end)
        end
    end

    for _, item in ipairs(MM2Module) do
        local typ = item.Type
        local args = item.Args or {}
        if typ == "Text" then
            local text = tostring(args[1] or "")
            if text ~= "" then addSection(text) end
        elseif typ == "Button" then
            addButton(tostring(args[1] or "Button"), args[2])
        elseif typ == "Toggle" then
            addToggle(tostring(args[1] or "Toggle"), args[2])
        elseif typ == "Input" then
            addInput(tostring(args[1] or "Input"), args[3])
        elseif typ == "ButtonGrid" then
            addGrid(args)
        end
    end

    -- Small open/close hotkey button for mobile/desktop.
    local reopen = Instance.new("TextButton")
    reopen.Size = UDim2.fromOffset(44,44)
    reopen.Position = UDim2.new(0, 15, 0.5, -22)
    reopen.BackgroundColor3 = Color3.fromRGB(25,25,30)
    reopen.Text = "MM2"
    reopen.TextColor3 = Color3.new(1,1,1)
    reopen.Font = Enum.Font.GothamBold
    reopen.TextSize = 10
    reopen.Parent = gui
    Instance.new("UICorner", reopen).CornerRadius = UDim.new(1,0)
    reopen.MouseButton1Click:Connect(function()
        main.Visible = not main.Visible
    end)
end

MM2Standalone.UI:notify("MM2 module loaded.")
