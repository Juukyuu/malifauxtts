RSS_Class = 'Marker';
------ CLASS VARIABLES ----------------------
local ChildObjs = {
    aura_obj = nil
};
local Conditions = {}
local state = {conditions={ Aura=0,Activated =0}};
local config={}
------ LIFE CICLE EVENTS --------------------
function onDestroy()
    if (ChildObjs.aura_obj ~= nil) then 
        ChildObjs.aura_obj.destruct() 
    end
end
function onLoad(save)
    rebuildAssets()
    self.UI.setXml(ui())
    removeLeftoverAura()
    showAura()
end
function onSave()
end
-- The aura ring has no script of its own: this marker moves it. (TTS 2.0 blocks
-- taking a marker out of a bag if its script writes scripts onto other objects.)
-- It follows auraParent (another object, see AuraFollowObject) or, if that's nil,
-- this marker.
local auraParent = nil
local lastFollowed = nil
function onUpdate()
    local aura = ChildObjs.aura_obj
    if aura == nil then return end
    if auraParent == nil then auraParent = nil end -- also clears a destroyed object
    local target = auraParent or self
    if not target.resting or lastFollowed ~= target then
        lastFollowed = target
        aura.setPosition(target.getPosition())
        aura.setRotation({0, target.getRotation().y, 0}) -- keep the aura flat: Malifaux measures horizontally
    end
end
------ STATE ACTIONS ------------------------
function SetInitialState(newState) --Tobe called from the reference card
end
function ModifyAura(params)
    local bound = self.getBoundsNormalized();
    state.conditions.Aura = math.max(0,state.conditions.Aura + params.amount);
    local newScale = 0;
    if state.conditions.Aura > 0 then
        newScale = state.conditions.Aura+(bound.size.x/2+0.02);
    end
    ChildObjs.aura_obj.setScale(Vector(newScale,1,newScale));
    SyncCondition("Aura")
end
function setConfig(newConfig)
    config=newConfig
    self.setName(newConfig.name)
    local thickness=0.01
    --

    --    thickness=newConfig.ht
    --end
    self.setCustomObject({
        image = newConfig.image;
        --thickness=thickness
    });
    --Converst bbcode to tts frendly floats
    local r=tonumber(string.sub(newConfig.color,2,3),16)/255
    local g=tonumber(string.sub(newConfig.color,4,5),16)/255
    local b=tonumber(string.sub(newConfig.color,6,7),16)/255
    self.setDescription(newConfig.rules)
    self.setColorTint({r,g,b})
    local x=0.365
    local y=0.2
    local z=0.365
    if newConfig.size=="40" then
        x=0.48666
        z=0.48666
    elseif newConfig.size=="50" then
        x=0.608
        z=0.608
    end

    self.setScale({x,1,z})
    self.reload()
end
function setThickness(thickness)
    self.setCustomObject({
        thickness=thickness
    });
end
------ MODEL MANIPULATION -------------------
function AuraFollowObject(params)
    auraParent = params.obj
end
function AuraResetFollow()
    auraParent = nil
end
------ UI GENERATION ------------------------
function Sync()
    self.UI.setXml(ui())
    --propagateToReferenceCard()
end
function SyncCondition(name)
    local secondary = Conditions[name].secondary;
    local imageName = (secondary == nil and name or (state.conditions[name] > 1 and name or secondary));
    local color = 'All';
    self.UI.setAttributes(color.."_ConditionImage_".. name, {
        color= Conditions[imageName].color .. (state.conditions[name] > 0  and 'ff' or 'ff'),
        image= imageName,
    });
        self.UI.setAttributes(color.."_ConditionText_".. name, {
        active= (Conditions[name].stacks and state.conditions[name] > 0 and 'true' or 'false'),
        text= state.conditions[name] 
    });
    if name == "Activated" then
        RefreshBaseColor()
    end
end
function ui() 
    return [[
        <Panel color="#FFFFFFff" height="0" width="0" rectAlignment="MiddleCenter" childForceExpandWidth="true" >]]..
        PlayerHUDPivot('All')..
        [[</Panel>
    ]];
end
function rebuildAssets()
    local assets = {};
    for conditionName, value in pairs(Conditions) do
        assets[#assets+1]={name=conditionName , url = value.url};
    end
    self.UI.setCustomAssets(assets)
    end
function PlayerHUDPivot(color)
    return [[
        <Panel id=']]..color..[[_PlayerHUDPivot'  height="160" width="128" position='0 0 -10' rotation='0 0 0' rectAlignment="MiddleCenter"  childForceExpandWidth="false">
        ]]..HUDConditions(color) ..[[
        </Panel>
    ]]
end
-- function PlayerHUDContainer(color)
-- return [[
-- <Panel id='PlayerHUD_Container' active='true' height="80" width="100%" rectAlignment="MiddleCenter"  rotation='0 0 0' position='0 50 0' childForceExpandWidth="false">]]..
-- HUDConditions(color) ..
-- [[</Panel>
-- ]]
-- end
function HUDConditions(color)
    return [[<Panel width="100%" rectAlignment="MiddleLeft" position='0 0 0' rotation='0 0 180' scale='4 4 4' > ]]..
        HUDSingleCondition(color,"Aura", 0 ,0) ..
    [[</Panel>]]
end
function UI_ModifyAura(p,alt) 
    if alt ~= '-3' then 
        ModifyAura({amount= (alt == '-1' and 1 or (alt == '-2' and -1) or 0 ) }) 
    end 
end
function HUDSingleCondition(color,name,x,y)
    local id = "ConditionFrame_" .. name ;
    return [[<Panel id="]] .. id ..[[" width="30" height="30" alignment='LowerLeft' position=']] ..(x* 32 ).. [[ ]] .. y*(32) .. [[ 0' ]] .. 
        [[onClick='UI_Modify]] .. name ..[[()'>]] ..
        HUDSingleConditionBody(color,name)..
    [[</Panel>]];
end
function HUDSingleConditionBody(color,name)
    local secondary = Conditions[name].secondary;
    local imageName = (secondary == nil and name or (state.conditions[name] > 1 and name or secondary));
    return [[
        <Image id="]]..color ..[[_ConditionImage_]]..name ..[[" image="]] .. imageName .. [[" color="]] .. Conditions[imageName].color .. (state.conditions[name] > 0  and 'ff' or 'ff') .. [[" rectAlignment='LowerLeft' width='30' height='30'/>
        <Text  id="]]..color ..[[_ConditionText_]]..name ..[[" active=']] .. (Conditions[name].stacks and state.conditions[name] > 0 and 'true' or 'false')  ..[['  fontSize='22' text=']] .. state.conditions[name] .. [[' color='#ffffff' fontStyle='Bold'  rectAlignment='LowerLeft' outline='#000000' outlineSize='1 1' />
    ]]
end
Conditions = {
    Aura = { url="https://raw.githubusercontent.com/RobMayer/TTSLibrary/master/ui/movenode.png", color="#99aa22", stacks=true }
}
-- Marks an aura ring as belonging to the marker with this GUID (aura memo).
AURA_MEMO_PREFIX = 'BaseMarkerAura:'
function disableCollider(obj)
    if obj == nil then return end
    local collider = obj.getComponent('BoxCollider') or obj.getComponent('MeshCollider')
    if collider ~= nil then collider.set('enabled', false) end
end
-- An aura ring is saved with the game, but nothing moves it after a reload until
-- showAura makes a new one. Delete the old one so it isn't left behind.
-- (Rings made before this change had their own script and delete themselves.)
function removeLeftoverAura()
    local memo = AURA_MEMO_PREFIX .. self.getGUID()
    for _, obj in ipairs(getObjects()) do
        if obj ~= self and obj.memo == memo then obj.destruct() end
    end
end
function showAura()
    local bound = self.getBoundsNormalized();
    local a=(state.conditions.Aura > 0) and (state.conditions.Aura+(bound.size.x/2)+0.02) or 0; --based on model base size
    local me = self
    local clr = self.getColorTint()
    ChildObjs.aura_obj=spawnObject({
        type='custom_model',
        position=self.getPosition(),
        rotation={0, self.getRotation().y, 0}, -- flat (yaw only), even on a slope
        scale={a,1,a},
        mass=0,
        use_gravity=false,
        sound=false,
        snap_to_grid=false,
        callback_function=function(b)
            b.setColorTint(clr)
            b.memo = AURA_MEMO_PREFIX .. self.getGUID() -- lets removeLeftoverAura find it after a reload
            -- Nothing should bump into the ring: turn its collider off now and again
            -- once the custom mesh has finished loading.
            disableCollider(b)
            Wait.condition(function() disableCollider(b) end,
                function() return b == nil or not b.loading_custom end)
            b.getComponent('MeshRenderer').set('receiveShadows',false)
            b.mass=0
            b.bounciness=0
            b.drag=0
            b.use_snap_points=false
            b.use_grid=false
            b.use_gravity=false
            b.auto_raise=false
            b.auto_raise=false
            b.sticky=false
            b.interactable=false
        end
        })
        ChildObjs.aura_obj.setCustomObject({
        mesh='https://raw.githubusercontent.com/RobMayer/TTSLibrary/master/components/arcs/round0.obj',
        collider='https://raw.githubusercontent.com/RobMayer/TTSLibrary/master/utility/null_COL.obj',
        material=3,
        specularIntensity=0,
        cast_shadows=false
    })
end