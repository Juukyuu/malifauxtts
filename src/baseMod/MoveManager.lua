local MoveState = {};

local MenuManager = nil
local MenuManagerGUID = "15fc7f";

------------ LIFE CICLE EVENTS --------------------

	function onLoad()
		MenuManager = getObjectFromGUID(MenuManagerGUID);
		InitMoveState()
		removeLeftoverHelpers()
	end

------------ STATE INITIALIZATION ------------------

function DefaultPlayer()
	return {
		active = false,
		object_target = nil,
		object_target_guid = '-1',
		
		moving = false,
		movingPlayer = '',
		currentMoveCenter = Vector(0,0,0),
		moveSteps = {},
		moveRange = 5,
		currentMoveCenterX = 0,
		currentMoveCenterY = 0,
		currentMoveCenterZ = 0,
		distanceLeft = 0,
		free_moving = false,
		destination	= Vector(0,0,0),

		move_obj = nil,
		mouse_obj = nil,
		doubleClickDetector = false,
	}
end

function InitMoveState()
	MoveState.Blue = DefaultPlayer()
	MoveState.Red = DefaultPlayer()
	MoveState.Black = DefaultPlayer()
end


------------- ACTIONS ------------------------------

	function SetMenuManager(params)
		MenuManager = params.menuManager;
	end
	function SelectPlayerMovingObject(color,objectGUID)
	end

------ MOVEMENT RUTINE ----------------------

	function StartControledMove(params)
		local color = params.color;
		local targetObj = params.obj;

		print( 'player ' .. color .. ' ctrl moving  '.. targetObj.getGUID()  );
		MoveState[color].active = 'true';
		MoveState[color].moving = true;
		MoveState[color].movingPlayer = GetPlayerFromColor(color);
		MoveState[color].object_target = params.obj;
		MoveState[color].object_target_guid = params.obj.getGUID();

		recalculate_move_center(color)
		spawnMoveShadow(color,false)
		spawnMouseChaser(color)
		MoveState[color].object_target.setLock(true) -- TODO Lock model?
		MoveState[color].object_target.setRotation(Vector(0,MoveState[color].object_target.getRotation().y,0))
	end

	function StartFreeMove(params)
		local color = params.color;
		local targetObj = params.obj;
		print( 'player ' .. color .. ' ctrl moving  '.. targetObj.getGUID()  );

		MoveState[color].active = true;
		MoveState[color].free_moving = true;
		MoveState[color].movingPlayer =  GetPlayerFromColor(color);
		MoveState[color].object_target = params.obj;
		MoveState[color].object_target_guid = params.obj.getGUID();
		
		recalculate_move_center(color);
		MoveState[color].object_target.setLock(true) -- TODO Lock model?
		MoveState[color].object_target.setRotation(Vector(0,MoveState[color].object_target.getRotation().y,0))
		
		spawnMoveShadow(color,true)
		spawnMouseChaser(color)
	end

	function AbortMove(params)
		local color = params.color;
		clean_move_flow(color)
	end

	function CompleteMove(params)
		local color = params.color;

		if #(MoveState[color].moveSteps) == 0 then
			MoveState[color].destination = MoveState[color].movingPlayer.getPointerPosition();
			MoveState[color].object_target.setPosition(MoveState[color].destination)
		else
			MoveState[color].object_target.setPosition(MoveState[color].currentMoveCenter)
		end

		clean_move_flow(color)
	end
	
	function ModifyMoveRange(params)
		local color = params.color;
		local amount = params.amount;
		MoveState[color].moveRange = math.max(MoveState[color].moveRange + params.amount, 0);
		recalculate_move_center(color);
	end

	function SetMoveRange(params)
		local color = params.color;
		local amount = params.amount;
		MoveState[color].moveRange = params.amount;
		recalculate_move_center(color);
	end

	function AddMoveStep(params)
		local color = params.color;

		if MoveState[color].free_moving then
			CompleteMove(params)
		else
			if MoveState[color].distanceLeft > 0.01 then
				local horizontalTarget = MoveState[color].movingPlayer.getPointerPosition();
				horizontalTarget.y = MoveState[color].currentMoveCenter.y;
				MoveState[color].destination = MoveState[color].currentMoveCenter:moveTowards(horizontalTarget,MoveState[color].distanceLeft)
			
				local hits = Physics.cast({
					origin       = MoveState[color].destination:add(Vector(0,20,0)),
					direction    = {0,-1,0},
					type         = 1,
					max_distance = 30,
				});
				local index = 1;
				
				while hits[index].hit_object.getVar("RSS_Class") ~= nil do
					index = index +1;
				end
				MoveState[color].destination.y  = hits[index].point.y;

				MoveState[color].move_obj.setPosition(MoveState[color].destination);
				MoveState[color].moveSteps[#MoveState[color].moveSteps+1] = {pos = MoveState[color].destination, shadow = MoveState[color].move_obj};
				MoveState[color].move_obj = nil;	
				recalculate_move_center(color);
				spawnMoveShadow(color,false)
			end

			if MoveState[color].doubleClickDetector == true then
				CompleteMove(params);
			else	
				Wait.time( function() MoveState[color].doubleClickDetector =false;end,0.3);
				MoveState[color].doubleClickDetector = true;
			end
		end
	end

	function RemoveMoveStep(params)
		local color = params.color;
		
		if MoveState[color].free_moving then
			AbortMove({color=color})
		else
			if #MoveState[color].moveSteps > 0 then
				MoveState[color].moveSteps[#MoveState[color].moveSteps].shadow.destruct()
				table.remove(MoveState[color].moveSteps,#MoveState[color].moveSteps);
				recalculate_move_center(color);
				if MoveState[color].move_obj ~= nil then
					MoveState[color].move_obj.destruct()
					MoveState[color].move_obj = nil;	
				end
				spawnMoveShadow(color,false)
			else
				AbortMove({color=color})
			end
		end
	end

	function clean_move_flow(color)
		MoveState[color].active = false;
		MoveState[color].moving = false;
		MoveState[color].free_moving = false;
		if MoveState[color].object_target ~= nil then -- nil if the model was deleted mid-move
			MoveState[color].object_target.call("AuraResetFollow");
		end
		MoveState[color].object_target = nil;
		MoveState[color].object_target_guid = '-1';

		if MoveState[color].move_obj ~= nil then
			MoveState[color].move_obj.destruct();
			MoveState[color].move_obj = nil;
		end

		if MoveState[color].mouse_obj ~= nil then
			MoveState[color].mouse_obj.destruct();
			MoveState[color].mouse_obj = nil;
		end
		for key,step in pairs(MoveState[color].moveSteps) do
			if (step.shadow ~= nil) then
				step.shadow.destruct();
			end
		end
		MoveState[color].moveSteps = {};
		MenuManager.call('CleanMovement',{color=color})
	end

	function recalculate_move_center(color)
		local previous_pos = MoveState[color].object_target.getPosition();
		local distDiff = MoveState[color].moveRange;
		for key,step in pairs(MoveState[color].moveSteps) do
			distDiff = distDiff - previous_pos:distance(step.pos);
			previous_pos = step.pos;
		end
		MoveState[color].currentMoveCenter = Vector(previous_pos.x,previous_pos.y,previous_pos.z);
		MoveState[color].currentMoveCenterX = previous_pos.x;
		MoveState[color].currentMoveCenterY = previous_pos.y;
		MoveState[color].currentMoveCenterZ = previous_pos.z;
		MoveState[color].distanceLeft = distDiff;
	end


----------- OBJECT SPAWNER --------------------------

	-- Two helper objects exist during a move:
	--   move_obj  : the see-through preview, with the distance text and trail
	--   mouse_obj : an invisible click catcher that stays under the pointer
	-- The helpers carry NO script of their own. TTS 2.0 restricts scripts that
	-- write code onto other objects, and without their code the preview froze
	-- and clicks did nothing. This script moves them from its own onUpdate, and
	-- the click catcher's panel calls OnMoveClick here.

	local HELPER_MESH     = 'https://steamusercontent-a.akamaihd.net/ugc/922542758751649800/E140136A8F24712A0CE7E63CF05809EE5140A8B7/'
	local HELPER_COLLIDER = 'https://raw.githubusercontent.com/RobMayer/TTSLibrary/master/utility/null_COL.obj'
	local HELPER_MEMO     = 'MoveManagerHelper'  -- marks helpers, so leftovers can be deleted on load
	local UI_SETTLE_FRAMES     = 3   -- frames to wait after giving the preview its UI before changing it
	local CLICKER_EVERY_FRAMES = 10  -- how often the click catcher catches up with the pointer

	-- Spawns a helper: no physics, can't be picked up, can't be collided with.
	-- onReady(obj) runs once its model has loaded (not if it was deleted first).
	function spawnHelper(position, scale, tint, onReady)
		local obj = spawnObject({
			type='custom_model',
			position=position,
			rotation=Vector(0,0,0),
			scale=scale,
			sound=false,
			snap_to_grid=false,
			callback_function=function(b)
				b.setColorTint(tint)
				b.memo = HELPER_MEMO
				b.getComponent('MeshRenderer').set('receiveShadows',false)
				b.mass=0
				b.bounciness=0
				b.drag=0
				b.use_snap_points=false
				b.use_grid=false
				b.use_gravity=false
				b.auto_raise=false
				b.sticky=false
				b.interactable=false
				disableHelperCollider(b)
				Wait.condition(
					function()
						if b == nil or b.isDestroyed() then return end
						disableHelperCollider(b)
						onReady(b)
					end,
					function() return b == nil or b.isDestroyed() or not b.loading_custom end
				)
			end
		})
		obj.setCustomObject({
			mesh=HELPER_MESH,
			collider=HELPER_COLLIDER,
			material=3,
			specularIntensity=0,
			cast_shadows=false
		})
		return obj
	end

	function disableHelperCollider(obj)
		local collider = obj.getComponent('BoxCollider') or obj.getComponent('MeshCollider')
		if collider ~= nil then collider.set('enabled',false) end
	end

	-- A game saved in the middle of a move also saves the helpers. Nothing uses
	-- them after a reload, so delete them.
	function removeLeftoverHelpers()
		for _, obj in ipairs(getAllObjects()) do
			if obj.memo == HELPER_MEMO or isOldHelper(obj) then obj.destruct() end
		end
	end

	-- Helpers made before they had a memo: unnamed, with exactly the helper
	-- mesh and the empty collider (nothing else in the mod uses that pair).
	function isOldHelper(obj)
		if obj.getName() ~= '' or (obj.memo ~= nil and obj.memo ~= '') then return false end
		local custom = obj.getCustomObject()
		return custom ~= nil and custom.mesh == HELPER_MESH and custom.collider == HELPER_COLLIDER
	end

	function spawnMoveShadow(color,free)
		local state = MoveState[color]
		local target = state.object_target
		local bound = target.getBoundsNormalized()
		local clr = target.getColorTint()
		clr.a = 0.5

		state.base_width = bound.size.x
		state.move_ui_ready = false
		state.move_obj = spawnHelper(state.currentMoveCenter, {bound.size.x,15,bound.size.z}, clr,
			function(b)
				b.UI.setXmlTable({DirectionFeedBack()})
				Wait.frames(function()
					-- Only if this is still the live preview (not a placed step).
					if state.move_obj == b then state.move_ui_ready = true end
				end, UI_SETTLE_FRAMES)
			end)
		target.call("AuraFollowObject",{obj = state.move_obj})
	end

	function spawnMouseChaser(color)
		local state = MoveState[color]
		state.mouse_clock = 0
		state.mouse_obj = spawnHelper(state.currentMoveCenter, {1,1,1}, Color(1,1,1,0),
			function(b)
				b.UI.setXmlTable({ClickHolder(color)})
			end)
	end

	-- The distance text and the trail on the preview.
	function DirectionFeedBack()
		return {
			tag='Panel',
			attributes={
				childForceExpandHeight='false',
				position='0 0 -10',
				rotation='0 0 0',
				scale='1 1 1',
				height=0,
				color='#aaaa3355',
				width=0
			},
			children={
				{
					tag='Panel',
					attributes={
						id='move_trail',
						rectAlignment='LowerCenter',
						height='50',
						width='100',
						spacing='5',
						color='#aaaa3355',
					}
				},
				{
					tag='text',
					attributes={
						id='current_mov_dist',
						height='30',
						width='70',
						rectAlignment='MiddleCenter',
						text='¨',
						offsetXY='0 0 0',
						rotation='0 0 180',
						color='#22ee22',
						fontSize='20',
						outline='#000000',
					}
				}
			}
		}
	end

	-- The invisible panel that receives the moving player's clicks.
	function ClickHolder(color)
		return {
			tag='Panel',
			attributes={
				childForceExpandHeight='false',
				position='0 0 0',
				rotation='0 0 0',
				scale='1 1 1',
				height=200,
				color='#00000000',
				width=200,
				onClick=self.getGUID() .. '/OnMoveClick', -- "guid/function": call it on this object
				visibility=color
			}
		}
	end

	-- Click on the click catcher: left adds a step (double click finishes the
	-- move), right removes the last step or cancels.
	function OnMoveClick(player,click)
		local state = MoveState[player.color]
		if state == nil or state.object_target == nil then return end -- no move going on
		if click == '-1' then
			AddMoveStep({color=player.color})
		elseif click == '-2' then
			RemoveMoveStep({color=player.color})
		end
	end

------------- FOLLOWING THE POINTER -----------------

	function onUpdate()
		for color, state in pairs(MoveState) do
			if state.active and state.object_target == nil then
				clean_move_flow(color) -- the model was deleted mid-move: end the move
			elseif state.object_target ~= nil and state.movingPlayer ~= nil then
				local pointer = state.movingPlayer.getPointerPosition()
				if pointer ~= nil then
					if state.move_obj ~= nil and state.move_ui_ready then updateMoveShadow(state, pointer) end
					if state.mouse_obj ~= nil then updateMouseChaser(state, pointer) end
				end
			end
		end
	end

	-- Puts the preview at the pointer, no further from the last step than the
	-- distance left, and shows the total distance moved.
	function updateMoveShadow(state, pointer)
		local center = state.currentMoveCenter
		local range    = state.free_moving and 200 or state.distanceLeft
		local maxRange = state.free_moving and 200 or state.moveRange

		local destination = Vector(center.x,center.y,center.z):moveTowards(Vector(pointer.x,center.y,pointer.z),range)
		local xDist = center.x - destination.x
		local zDist = destination.z - center.z
		local distance = math.sqrt(xDist*xDist + zDist*zDist)

		state.move_obj.setPosition(destination)
		state.move_obj.setRotation({x=0, y=math.atan2(zDist,xDist) * 180 / math.pi + 90, z=0})

		-- Only send the text and trail when the shown number changes.
		local text = (math.floor((maxRange - range + distance + 0.04)*10)/10) .. '¨'
		if text ~= state.shown_distance or state.shown_on ~= state.move_obj then
			state.shown_distance = text
			state.shown_on = state.move_obj
			if not state.free_moving then
				state.move_obj.UI.setAttribute('move_trail','height',distance * 100 / state.base_width)
			end
			state.move_obj.UI.setAttribute('current_mov_dist','text',text)
		end
	end

	function updateMouseChaser(state, pointer)
		state.mouse_clock = state.mouse_clock - 1
		if state.mouse_clock > 0 then return end
		state.mouse_clock = CLICKER_EVERY_FRAMES
		state.mouse_obj.setPosition(Vector(pointer.x,pointer.y + 0.3,pointer.z))
	end

	--------------- UTILITY -----------------------------

	function GetPlayerFromColor(color)
		for _, player in pairs(Player.getPlayers()) do
			if player.color == color then
				return player;
			end
		end
	end

	function PrintTable(table, name)
		if name ~= nil then
			print("-------" .. name .. "---------")
		end
		for key,val in pairs(table) do
			print(key .. "-> " .. val)
		end
	end