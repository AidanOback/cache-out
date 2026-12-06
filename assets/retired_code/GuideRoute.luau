-- Geometry only: arrow positions are anchored to the route, never to the camera.
local Route = {}

function Route.Length(points, first)
	local length = 0
	for i = first or 1, #points - 1 do length += (points[i+1] - points[i]).Magnitude end
	return length
end

function Route.Project(points, position)
	local best, distance, index, remaining = nil, math.huge, 1, 0
	local tail = Route.Length(points)
	for i = 1, #points - 1 do
		local a, delta = points[i], points[i+1] - points[i]
		local length = delta.Magnitude
		tail -= length
		local t = length > .001 and math.clamp((position-a):Dot(delta)/(length*length),0,1) or 0
		local point = a + delta*t
		local gap = (position-point).Magnitude
		if gap < distance then best,distance,index,remaining = point,gap,i,tail+length*(1-t) end
	end
	return best, distance, index, remaining
end

function Route.Samples(points, spacing)
	local result, distance = {}, spacing / 2
	-- Sampling backwards anchors the spacing to the destination, so a replaced
	-- approach does not slide arrows along an unchanged suffix of the route.
	for i = #points, 2, -1 do
		local delta = points[i] - points[i-1]
		local length = delta.Magnitude
		if length > .001 then
			while distance < length do
				table.insert(result, {Position=points[i]-delta.Unit*distance, Direction=delta.Unit})
				distance += spacing
			end
			distance -= length
		end
	end
	return result
end

function Route.ShouldReplace(currentLength, candidateLength, ratio, saving)
	return candidateLength + saving < currentLength and candidateLength < currentLength * ratio
end

return Route
