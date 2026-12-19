-- The Informants tile (bdcaa6). The markers are placed by Game Setup
-- (place_informants_markers in baseMod/SchemeManager/GameSetup.lua), which uses the same
-- centerline code as the GG1 strategies. This tile's button just asks it to.
local GAME_SETUP_GUID = "239ba9"

function onLoad()
    self.createButton({
        label=tostring(val),
        click_function="setUpStrat",
        tooltip=ttText,
        function_owner=self,
        position={0,0.05,-0.2},
        height=600,
        width=1000,
        alignment = 3,
        scale={x=1.5, y=1.5, z=1.5},
        font_size=600,
        font_color=f_color,
        color={0,0,0,0}
        })

end

function setUpStrat()
    local gameSetup = getObjectFromGUID(GAME_SETUP_GUID)
    if gameSetup == nil then
        broadcastToAll("Informants: Game Setup (" .. GAME_SETUP_GUID .. ") not found.", Color.red)
        return false
    end
    return gameSetup.call("place_informants_markers")
end

-- Menu Manager still calls this whenever the deployment changes. Nothing to do.
function setDeployment(mode)
end
