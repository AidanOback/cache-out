local route, service = modules.GuideRoute, modules.GuidePathService
local world = services.Workspace
local savedRay,savedBlock,savedPlayers = world.Raycast,world.Blockcast,services.Players.GetPlayers
local savedTarget,savedExit,savedTaken = world:GetAttribute("ObjectivePosition"),world:GetAttribute("ExfilPosition"),world:GetAttribute("ObjectiveTaken")
local p=player(88120);p:SetAttribute("InRound",true)
local character=object("Model");character.Parent=world;p.Character=character
local root=object("Part");root.Name,root.Size,root.CFrame,root.Parent="HumanoidRootPart",Vector3.new(2,2,1),CFrame.new(0,3,0),character
local body=object("Humanoid");body.Health,body.HipHeight,body.Parent=150,2,character
services.Players.GetPlayers=function() return {p} end
world.Raycast=function() return nil end
local blockedApproach=false
world.Blockcast=function() return blockedApproach and {} or nil end
local objective=Vector3.new(30,0,20)
world:SetAttribute("ObjectivePosition",objective);world:SetAttribute("ExfilPosition",Vector3.new(30,16,20));world:SetAttribute("ObjectiveTaken",false)
local main={Vector3.zero,Vector3.new(0,0,20),objective}
local calls,paths=0,{}
local failing=false
local nextPoints,whileComputing
services.PathfindingService.CreatePath=function(_,options)
    check(options.AgentRadius==2 and options.AgentCanJump==false,"Guide pathfinder uses walking clearance, not wall-crossing jump shortcuts")
    local path={Status=Enum.PathStatus.Success,Blocked={}}
    function path.Blocked:Connect(callback) path.OnBlocked=callback;return {Disconnect=function() path.OnBlocked=nil end} end
    function path:ComputeAsync(start,finish)
        calls+=1;self.Start,self.Finish=start,finish
        if whileComputing then whileComputing() end
        self.Status=failing and Enum.PathStatus.NoPath or Enum.PathStatus.Success
        self.Points=nextPoints or main;nextPoints=nil
    end
    function path:GetWaypoints()
        local points={};for _,pos in self.Points do table.insert(points,{Position=pos}) end;return points
    end
    function path:Destroy() self.Destroyed=true end
    table.insert(paths,path);return path
end
now+=100
local first=service.Request(p,Vector3.new(999,999,999))
check(first.Status=="Ready" and #first.Main==3 and paths[1].Finish==objective,
    "Guide computes the server objective around a corner and ignores forged client destinations")
check(first.Remaining==50 and #first.Connector==0,"Guide distance follows both corridor legs instead of straight-line proximity")
check(service.Request(p)==nil and calls==1,"Repeated guide requests cannot flood pathfinding")
local samples=route.Samples(first.Main,7)
for _,sample in samples do check(sample.Position.X==0 or sample.Position.Z==20,"Fixed main arrows stay on the L-shaped corridor") end
root.CFrame=CFrame.new(0,3,8);now+=1.1
local follow=service.Request(p)
check(follow.Revision==first.Revision and calls==1 and follow.Main==first.Main,
    "Walking along the route does not recompute or move the main arrows")
root.CFrame=CFrame.new(8,3,8);now+=1.1
nextPoints={Vector3.new(8,0,8),Vector3.new(8,0,20),Vector3.new(0,0,20),Vector3.new(0,0,8)}
local reconnect=service.Request(p)
check(reconnect.Status=="Ready" and reconnect.Main==first.Main and #reconnect.Connector==4,
    "Leaving the route adds a pathfound connecting trail while retaining the stable main trail")
local connectorPath=paths[#paths]
connectorPath.OnBlocked(2);nextPoints=reconnect.Connector;now+=1.1
local connectorRepair=service.Request(p)
check(connectorPath.Destroyed and connectorRepair.Main==first.Main and #connectorRepair.Connector==4,
    "A blocked connector reroutes even while stationary without moving the main arrows")
root.CFrame=CFrame.new(2,3,8);blockedApproach=true;now+=1.1
nextPoints={Vector3.new(2,0,8),Vector3.new(2,0,12),Vector3.new(0,0,12),Vector3.new(0,0,8)}
local wall=service.Request(p)
check(#wall.Connector==4,"A wall two studs from the main route still requires a connecting path")
blockedApproach=false;root.CFrame=CFrame.new(0,3,8);now+=1.1
local rejoined=service.Request(p)
check(#rejoined.Connector==0 and rejoined.Revision==first.Revision,"Rejoining removes only the connecting trail")
paths[1].OnBlocked(2);nextPoints={Vector3.new(0,0,8),Vector3.new(-8,0,8),Vector3.new(-8,0,20),objective};now+=1.1
local rerouted=service.Request(p)
check(rerouted.Revision>first.Revision and paths[1].Destroyed,"A blockage ahead replaces the path and cleans up its old observer")
world:SetAttribute("ObjectiveTaken",true);nextPoints={Vector3.new(0,0,8),Vector3.new(0,16,8),Vector3.new(30,16,20)};now+=1.1
local upstairs=service.Request(p)
check(upstairs.Target.Y==16 and paths[#paths].Finish.Y==16,"Taking the item changes the authoritative destination to upstairs extraction")
service.Clear(p);failing=true;now+=1.1
local missing=service.Request(p)
check(missing.Status=="NoPath" and missing.Main==nil,"Failed navigation returns no arrows instead of a line through the wall")
failing=false;now+=2.1
whileComputing=function() p:SetAttribute("InRound",false) end
local stale=service.Request(p);whileComputing=nil
check(stale.Status=="Inactive" and paths[#paths].Destroyed,"Leaving the raid during pathfinding discards the completed stale path")
service.Clear(p);p:SetAttribute("InRound",true);world:SetAttribute("ObjectiveTaken",false);now+=2.1
whileComputing=function()
    local path=paths[#paths]
    failing=(path.Finish-objective).Magnitude<.1
end
local pedestal=service.Request(p);whileComputing=nil;failing=false
check(pedestal.Status=="Ready" and (paths[#paths].Finish-objective).Magnitude==modules.GuideConfig.ItemApproachRadius,
    "An unwalkable item pedestal uses a nearby visible pickup approach instead of losing the whole route")
check(route.ShouldReplace(100,70,.85,8) and not route.ShouldReplace(100,97,.85,8),
    "Only a meaningful shorter route replaces the main trail, preventing route jitter")
local below=Vector3.new(10,0,0)
local _,distance=route.Project({Vector3.new(0,16,0),Vector3.new(20,16,0)},below)
check(distance==16,"Route projection distinguishes stacked floors")
service.Clear(p);character:Destroy()
world.Raycast,world.Blockcast,services.Players.GetPlayers=savedRay,savedBlock,savedPlayers
world:SetAttribute("ObjectivePosition",savedTarget);world:SetAttribute("ExfilPosition",savedExit);world:SetAttribute("ObjectiveTaken",savedTaken)
