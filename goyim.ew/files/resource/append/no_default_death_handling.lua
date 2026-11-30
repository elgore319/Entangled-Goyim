local vanilla_on_player_died = OnPlayerDied

function OnPlayerDied(player_entity)
    -- With no proxy the mod is off, so dying must end the run as usual.
    if not ModSettingGet("goyim.ew.proxy_connected") then
        if vanilla_on_player_died ~= nil then
            return vanilla_on_player_died(player_entity)
        end
        return
    end
    print("Default death handling prevented")
end
