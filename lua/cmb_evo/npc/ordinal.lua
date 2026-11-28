-----------------------------------------------------------
-- Ordinal Soldier
-- Model Credits: TBD
-----------------------------------------------------------

NPC.Name = "Combine Ordinal"
NPC.Class = "npc_combine_s"
NPC.Model = "models/hl2_combine_ordinal.mdl" -- TODO: Hex this model
NPC.Skin = 0
NPC.Weapons = {"weapon_ar2"}
NPC.KeyValues = {
    tacticalvariant = "0",
    numgrenades = "5",
}
NPC.SpawnFlags = 256 -- "Long Visibility/Shoot"
NPC.Tags = {}

if CLIENT then return end

function NPC:OnSpawn(ply)
    self.CmbEvoOrdinalNextRadio = CurTime() + 1 --math.Rand(3, 5)

    if not IsValid(self:GetActiveWeapon()) then
        self:Give("weapon_ar2")
    end
    self.CmbEvoPrimaryWeapon = self:GetActiveWeapon()
    self:Give("cmbevo_ordinal_radio")
    self:SelectWeapon(self.CmbEvoPrimaryWeapon)
end


function CMBEVO.Ordinal_UnassignRadio(npc, interrupt)
    SafeRemoveEntity(npc.CmbEvoOrdinalGlow)
    if npc.CmbEvoOrdinalSound then
        npc.CmbEvoOrdinalSound:Stop()
        npc.CmbEvoOrdinalSound = nil
    end
    npc.CmbEvoOrdinalRadio = false
    npc:SetNPCState(NPC_STATE_ALERT)
    npc.CmbEvoOrdinalNextRadio = CurTime() + math.Rand(12, 18)
    SetGlobal2Entity("CMBEVO_ActiveOrdinal", nil)

    SetGlobal2Float("CMBEVO_NextOrdinalTime", CurTime() + 6)

    if IsValid(npc:GetActiveWeapon()) then
        npc:GetActiveWeapon():SetNextPrimaryFire(CurTime() + 1)
    end

    if interrupt then
        npc:PlaySentence("COMBINE_ANNOUNCE", 0, 1)
        npc:SetSchedule(SCHED_COWER)
    else
        npc:PlaySentence("COMBINE_PLAYERHIT", 0, 1)
        npc:SetActivity(ACT_SIGNAL_GROUP)
        npc:SetSchedule(SCHED_ALERT_STAND)
    end

    if IsValid(npc.CmbEvoOrdinalTarget) then
        npc:AddEntityRelationship(npc.CmbEvoOrdinalTarget, D_HT, 999)
    end

    npc:SelectWeapon(npc.CmbEvoPrimaryWeapon)
end

function NPC:Think()

    -- Only one ordinal can call in suppression at a time.
    local activeordinal = GetGlobal2Entity("CMBEVO_ActiveOrdinal")
    if self.CmbEvoOrdinalNextRadio < CurTime() and GetGlobal2Float("CMBEVO_NextOrdinalTime", 0) < CurTime()
            and not IsValid(activeordinal) and IsValid(self:GetEnemy())
            and math.random() <= (self:GetEnemy():IsPlayer() and 1 or 0.25)
            and self:GetEnemy():GetPos():DistToSqr(self:GetPos()) >= 512 * 512 then
        SetGlobal2Entity("CMBEVO_ActiveOrdinal", self)

        self.CmbEvoOrdinalTarget = self:GetEnemy()
        self.CmbEvoOrdinalTargetPos = self:GetEnemy():GetPos()
        self.CmbEvoOrdinalTargetClass = self:GetEnemy():GetClass()
        self.CmbEvoOrdinalChecks = 0
        self.CmbEvoOrdinalRadio = false

        self:SetActivity(ACT_SIGNAL_HALT)

        self:PlaySentence("COMBINE_FLANK", 0, 1)

        self:SelectWeapon("cmbevo_ordinal_radio")

        self:AddEntityRelationship(self.CmbEvoOrdinalTarget, D_FR, 999)

        self:SetSchedule(SCHED_BACK_AWAY_FROM_ENEMY)
    end

    if self == GetGlobal2Entity("CMBEVO_ActiveOrdinal") then

        if not IsValid(self.CmbEvoOrdinalTarget) then
            for _, ent in ipairs(ents.FindByClass(self.CmbEvoOrdinalTargetClass)) do
                if ent:TestPVS(self.CmbEvoOrdinalTargetPos) and ent:GetPos():DistToSqr(self.CmbEvoOrdinalTargetPos) <= 728 * 728 then
                    self.CmbEvoOrdinalTarget = ent
                    self.CmbEvoOrdinalTargetPos = ent:GetPos()
                    break
                end
            end

            if not IsValid(self.CmbEvoOrdinalTarget) then
                CMBEVO.Ordinal_UnassignRadio(self)
                return
            end
        end
        self:SetEnemy(self.CmbEvoOrdinalTarget, false)

        if not self.CmbEvoOrdinalRadio then
            if not self:Visible(self.CmbEvoOrdinalTarget) or self.CmbEvoOrdinalTarget:GetPos():DistToSqr(self:GetPos()) >= 728 * 728 then
                self.CmbEvoOrdinalChecks = self.CmbEvoOrdinalChecks + 1
            else
                if self.CmbEvoOrdinalChecks > 0 then
                    self:SetSchedule(SCHED_BACK_AWAY_FROM_ENEMY)
                end
                self.CmbEvoOrdinalChecks = 0
                self.CmbEvoOrdinalTargetPos = self.CmbEvoOrdinalTarget:GetPos()
            end

            if self.CmbEvoOrdinalChecks >= 2 then
                self.CmbEvoOrdinalRadio = true
                self.CmbEvoOrdinalNextMortar = CurTime() + 2

                self:PlaySentence("COMBINE_REFIND_ENEMY", 0, 1)

                self.CmbEvoOrdinalSound = CreateSound(self, "npc/scanner/combat_scan_loop1.wav")
                self.CmbEvoOrdinalSound:PlayEx(1, 95)
                self.CmbEvoOrdinalSound:SetSoundLevel(110)

                local slglow = ents.Create("env_sprite")
                slglow:SetKeyValue("model", "sprites/glow04_noz.vmt")
                slglow:SetKeyValue("scale", "1")
                slglow:SetKeyValue("rendermode", "5")
                slglow:SetKeyValue("renderamt", "200")
                slglow:SetKeyValue("rendercolor", "50 50 255")
                slglow:SetAttachment(self, 2) -- deprecate my balls
                slglow:Spawn()
                slglow:Fire("ShowSprite")
                self.CmbEvoOrdinalGlow = slglow
            end
        end

        if self.CmbEvoOrdinalRadio then

            if self:Visible(self.CmbEvoOrdinalTarget) then
                if self.CmbEvoOrdinalTarget:GetPos():DistToSqr(self:GetPos()) <= 256 * 256 then
                    CMBEVO.Ordinal_UnassignRadio(self, true)
                    return
                end
                self.CmbEvoOrdinalTargetPos = self.CmbEvoOrdinalTarget:GetPos()
            end

            self:SetSchedule(SCHED_COWER)

            if self.CmbEvoOrdinalNextMortar > 0 and self.CmbEvoOrdinalNextMortar < CurTime() then
                self.CmbEvoOrdinalNextMortar = 0
                local shots = self.CmbEvoOrdinalTarget:IsPlayer() and 5 or 3
                local shotdelay = 2.5
                local radiusmult = self.CmbEvoOrdinalTarget:IsPlayer() and 1 or 0.5

                for j = 1, shots do
                    timer.Simple((j - 1) * shotdelay, function()
                        if not IsValid(self) or GetGlobal2Entity("CMBEVO_ActiveOrdinal") ~= self then return end

                        local radius = radiusmult * Lerp(math.Clamp((j - 1) / (shots - 1), 0, 1), 512, 256)

                        local targetpos = self.CmbEvoOrdinalTargetPos
                        local start_tr = util.TraceLine({
                            start = self.CmbEvoOrdinalTargetPos,
                            endpos = self.CmbEvoOrdinalTargetPos + Vector(0, 0, 2048),
                            mask = MASK_SOLID_BRUSHONLY,
                        })
                        if start_tr.Fraction > 0.5 or start_tr.HitSky then
                            targetpos = start_tr.HitPos
                        else
                            targetpos = self.CmbEvoOrdinalTargetPos + Vector(0, 0, 2048)
                        end

                        -- Attempt to find a nearby shot placement that is either open air or close enough
                        local pos = nil
                        for i = 1, 5 do
                            local newpos = targetpos + Vector(math.Rand(-radius, radius), math.Rand(-radius, radius), 0)
                            local shot_tr = util.TraceLine({
                                start = newpos,
                                endpos = newpos - Vector(0, 0, 2048),
                                mask = MASK_SOLID_BRUSHONLY,
                            })

                            if not shot_tr.AllSolid and math.abs(shot_tr.HitPos.z - self.CmbEvoOrdinalTargetPos.z) <= 1024 then
                                newpos = shot_tr.HitPos
                                pos = newpos
                                break
                            end
                        end

                        if not pos then
                            for i = 1, 5 do
                                pos = self.CmbEvoOrdinalTargetPos + Vector(math.Rand(-radius, radius), math.Rand(-radius, radius), 0)
                                local shot_tr = util.TraceLine({
                                    start = pos,
                                    endpos = pos + Vector(0, 0, 2048),
                                    mask = MASK_SOLID_BRUSHONLY,
                                })

                                if not shot_tr.AllSolid then
                                    break
                                end
                            end
                        end

                        if pos then
                            local shotent = ents.Create("cmbevo_suppression_shot")
                            if not IsValid(shotent) then return end
                            shotent:SetOwner(self)
                            shotent:SetPos(pos)
                            shotent:Spawn()

                            self:PlaySentence("COMBINE_ALERT", math.Rand(0, 0.25), 1)
                        else
                            CMBEVO.Ordinal_UnassignRadio(self)
                        end
                    end)
                end

                timer.Simple(shots * shotdelay, function()
                    if not IsValid(self) or GetGlobal2Entity("CMBEVO_ActiveOrdinal") ~= self then return end
                    CMBEVO.Ordinal_UnassignRadio(self)
                end)
            end
        end
    end
end