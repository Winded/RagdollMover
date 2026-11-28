if CLIENT then
    -- For developers: If you're wondering about the increased net cost all of a sudden if you've installed Ragdoll Mover,
    -- this is the cause. To preserve Ragdoll Mover's legacy systems without breaking anything, the view module is 
    -- meant to replace the view state depending on if the player is in third person or not

    local updateCVar = CreateConVar("ragdollmover_view_updateinterval", '0.01', {FCVAR_ARCHIVE, FCVAR_CHEAT}, "The window in seconds which a client equipped with Ragdoll Mover shall send its view", 0, 1)

    local EPSILON = 1e-3
    local lastCheck = CurTime()
    ---@param pl Player
    ---@param mode string?
    local function getTool(pl, mode)
        local wep = pl:GetWeapon( "gmod_tool" )
        if ( not IsValid( wep ) or not wep.GetToolObject ) then return nil end

        local tool = wep:GetToolObject( mode )
        if ( not tool ) then return nil end

        return tool
    end

    local lastCursorState = false
    local function calcView()
        local pl = LocalPlayer()
        -- Tick runs even if pl is nonexistent so make sure
        -- we exist
        if not IsValid(pl) then return end

        local now = CurTime()
        if now - lastCheck < updateCVar:GetFloat() then return end
        lastCheck = now

        -- Extra check to make sure we have the GetActiveWeapon method
        -- Only happens if pl is NULL, but do this just in case
        local weap = pl.GetActiveWeapon and pl:GetActiveWeapon()
        local tool = getTool(pl)
        local equipped = IsValid(weap) and weap:GetClass() == "gmod_tool" and tool and tool:GetMode() == "ragdollmover"
        if not equipped then return end

        local angles = MainEyeAngles()
        local mainEyePos = MainEyePos()
        local plEyePos = pl:EyePos()
        local offset = plEyePos - mainEyePos
        local cursorVisible = vgui.CursorVisible()
        local cursorStateChanged = lastCursorState ~= cursorVisible
        local offsetDiffers = offset:LengthSqr() >= EPSILON

        net.Start("rgmSendView", true)
        net.WriteDouble(mainEyePos[1])
        net.WriteDouble(mainEyePos[2])
        net.WriteDouble(mainEyePos[3])
        net.WriteAngle(angles)
        net.WriteBool(cursorVisible)
        net.WriteBool(offsetDiffers or cursorStateChanged)
        net.SendToServer()
        lastCursorState = cursorVisible
    end
    -- This was originally Think (updates aren't fast enough), and then CalcView (doesn't function when another view is overriding)
    -- now it is Tick (updates fast enough and accepts calcview overrides)
    -- oh how the think ticks
    hook.Remove("Tick", "rgmSendView")
    hook.Add("Tick", "rgmSendView", calcView)
else
    RAGDOLLMOVER_VIEWS = {}

    hook.Add("SetupMove", "rgmAddView", function (pl)
        if not RAGDOLLMOVER_VIEWS[pl] then
            RAGDOLLMOVER_VIEWS[pl] = {Vector(), Angle(), false, false}
        end
    end)

    hook.Add("PlayerDisconnected", "rgmClearView", function(pl)
        RAGDOLLMOVER_VIEWS[pl] = nil
    end)

    util.AddNetworkString("rgmSendView")
    net.Receive("rgmSendView", function (len, ply)
        local eyePosX = net.ReadDouble()
        local eyePosY = net.ReadDouble()
        local eyePosZ = net.ReadDouble()
        local eyeVec = net.ReadAngle()
        local cursorVisible = net.ReadBool()
        local inThirdPerson = net.ReadBool()
        RAGDOLLMOVER_VIEWS[ply][1]:SetUnpacked(eyePosX, eyePosY, eyePosZ)
        RAGDOLLMOVER_VIEWS[ply][2]:Set(eyeVec)
        RAGDOLLMOVER_VIEWS[ply][3] = cursorVisible
        RAGDOLLMOVER_VIEWS[ply][4] = inThirdPerson
    end)
end