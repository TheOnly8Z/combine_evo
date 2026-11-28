AddCSLuaFile()

ENT.Type                     = "anim"
ENT.Base                     = "base_entity"
ENT.RenderGroup              = RENDERGROUP_TRANSLUCENT

ENT.PrintName                = "Suppression Beam"
ENT.Category                 = ""

ENT.Spawnable                = false

function ENT:SetupDataTables()
    self:NetworkVar("Float", 0, "Radius")
    self:NetworkVar("Float", 2, "Delay")
    self:NetworkVar("Float", 3, "StartTime")

    self:NetworkVar("Int", 0, "Damage")

    self:SetRadius(256)
    self:SetDamage(90)
    self:SetDelay(2)
end

function ENT:Trigger()
end

function ENT:Initialize()
    self:SetStartTime(CurTime())

    if SERVER then
        self:SetModel("models/dav0r/hoverball.mdl")
        --self:SetNoDraw(true)
        self:DrawShadow(false)
        self:SetSolid(SOLID_NONE)
        self:SetMoveType(MOVETYPE_NONE)

        local tr = util.TraceLine({
            start = self:GetPos(),
            endpos = self:GetPos() - Vector(0, 0, 32),
            filter = self,
            mask = MASK_SOLID_BRUSHONLY
        })
        self:SetPos(tr.HitPos + tr.HitNormal * 4)
        self:SetAngles(tr.HitNormal:Angle())

        self:EmitSound("@weapons/mortar/mortar_fire1.wav", 80, 100, 1, CHAN_ITEM)

        local duration = SoundDuration("weapons/mortar/mortar_shell_incomming1.wav")
        timer.Simple(self:GetDelay() - duration, function()
            if IsValid(self) then
                self:EmitSound("weapons/mortar/mortar_shell_incomming1.wav", 80, 100, 1, CHAN_WEAPON)
                sound.EmitHint(SOUND_DANGER, self:GetPos(), self:GetRadius(), duration + 0.5, self)
            end
        end)

    elseif CLIENT then
        self:SetRenderBoundsWS(self:GetPos() - Vector(self:GetRadius(), self:GetRadius(), 0), self:GetPos() + Vector(self:GetRadius(), self:GetRadius(), 2048))
    end
end

function ENT:Think()
    if not self.Exploded and self:GetStartTime() > 0 and CurTime() > self:GetStartTime() + self:GetDelay() then
        self:Explode()
    end
    --[[]
    if CLIENT and self:GetStartTime() > 0 then
        self:DrawEffects()
    end
    ]]
end


function ENT:Explode()
    self.Exploded = true
    if CLIENT then return end

    local radsqr = math.pow(self:GetRadius() + 256, 2)
    for _, ply in player.Iterator() do
        if not ply:TestPVS(self:GetPos()) then continue end

        local distsqr = ply:GetPos():DistToSqr(self:GetPos())
        if distsqr > radsqr then continue end

        local tr = util.TraceLine({
            start = ply:EyePos(),
            endpos = self:GetPos(),
            filter = {ply, self},
            mask = MASK_SOLID_BRUSHONLY
        })

        local duration = 0.5 + math.pow(1 - distsqr / radsqr, 2) * 0.5
        local alpha = math.pow((1 - distsqr / radsqr) * (tr.Fraction < 1 and 0.25 or 1), 4) * 100

        ply:ScreenFade(SCREENFADE.IN, Color(150, 220, 255, alpha), duration, 0)
    end

    local dmginfo = DamageInfo()
    dmginfo:SetAttacker(IsValid(self:GetOwner()) and self:GetOwner() or self)
    dmginfo:SetInflictor(self)
    dmginfo:SetDamage(self:GetDamage())
    dmginfo:SetDamageType(DMG_DISSOLVE + DMG_ENERGYBEAM)

    util.BlastDamageInfo(dmginfo, self:GetPos(), self:GetRadius())

    self:EmitSound("^weapons/mortar/mortar_explode" .. math.random(1, 3) .. ".wav", 100, 100, 1, CHAN_WEAPON)

    local eff = EffectData()
    eff:SetOrigin(self:GetPos())
    eff:SetNormal(self:GetForward())
    eff:SetRadius(self:GetRadius() / 2)
    util.Effect("AR2Explosion", eff)

    util.ScreenShake(self:GetPos(), 150, 30, 1.5, self:GetRadius() + 328, true)

    SafeRemoveEntityDelayed(self, 1)
end

if SERVER then return end

-- Some bullshit from Valve Software idk
local last_amt = -1
local last_exp = 0
local function bias(x, bias_amount)
    if last_amt ~= bias_amt then
        last_exp = math.log(bias_amount) * -1.4427
    end
    return math.pow(x, last_exp)
end

local function gain(x, bias_amount)
    if x < 0.5 then
        return 0.5 * bias(2 * x, 1 - bias_amount)
    else
        return 1 - 0.5 * bias(2 - 2 * x, 1 - bias_amount)
    end
end

local event_interval = 1 / 128
local ground_material = Material("effects/combinemuzzle2_nocull")
local beam_material = Material("sprites/physbeam")
function ENT:DrawTranslucent(flags)

    local ft = FrameTime()
    if ft <= 0 then
        return
    end

    if self:GetStartTime() <= 0 then
        return
    end

    --if bit.band(flags, STUDIO_TWOPASS) then return end

    local val
    local perc
    local ending

    if CurTime() < self:GetStartTime() + self:GetDelay() then
        val = math.Clamp((CurTime() - self:GetStartTime()) / self:GetDelay(), 0, 1)
        perc = gain(val, 0.2)
        ending = false
    else
        val = 1 - math.Clamp((CurTime() - self:GetStartTime() - self:GetDelay()) / 1, 0, 1)
        perc = gain(val, 0.75)
        ending = true
    end

    local alpha = perc * 255
    local scale = ending and self:GetRadius() or self:GetRadius() * (0.1 + 0.9 * perc)

    local oldblend = render.GetBlend()
    render.SetBlend(1)
    render.SetMaterial(ground_material)
    render.DrawQuadEasy(self:GetPos(), self:GetForward(), scale, scale, Color(alpha, alpha, alpha, alpha), 0)

    local alpha_beam = math.min(255, alpha * 2)
    render.SetMaterial(beam_material)
    render.DrawBeam(self:GetPos(), self:GetPos() + Vector(0, 0, 4096), perc * 128, 0, 4096, Color(alpha_beam, alpha_beam, alpha_beam, alpha_beam))

    local emitter = ParticleEmitter(self:GetPos())
    if not ending then
        -- rising particles
        local delta = ft
        while delta >= (self.NextEvent or 0) do
            delta = delta - (self.NextEvent or 0)
            self.NextEvent = event_interval

            local radius = self:GetRadius() * 0.25 * perc
            local pos = self:GetPos() + Angle(0, math.Rand(0, 360), 0):Forward() * math.Rand(0, radius) + Vector(0, 0, math.Rand(-8, 8))

            local smoke = emitter:Add("effects/spark", pos)

            smoke:SetVelocity(Vector(math.Rand(-4, 4), math.Rand(-4, 4), math.Rand(32, 256) * bias(val, 0.25)))
            smoke:SetStartAlpha(alpha)
            smoke:SetEndAlpha(0)
            smoke:SetStartSize(math.Rand(4, 8) * perc)
            smoke:SetEndSize(0)
            smoke:SetRoll( math.Rand(0, 360) )
            smoke:SetRollDelta( math.Rand(-8, 8) * perc )
            smoke:SetColor( alpha, alpha, alpha )
            smoke:SetDieTime(math.Rand(0.5, 1))
        end
        self.NextEvent = (self.NextEvent or 0) - delta
    else
        -- exploding particles
        local delta = ft
        while delta >= (self.NextEvent or 0) do
            delta = delta - (self.NextEvent or 0)
            self.NextEvent = event_interval

            local radius = 48 * perc

            local pos = self:GetPos() + Angle(0, math.Rand(0, 360), 0):Forward() * math.Rand(0, radius) + Vector(0, 0, math.Rand(-8, 8))
            local smoke = emitter:Add("effects/spark", pos)

            smoke:SetVelocity((VectorRand() + Vector(0, 0, 1)) * perc * 750)
            smoke:SetStartAlpha(alpha)
            smoke:SetEndAlpha(0)
            smoke:SetStartSize(math.Rand(2, 4) * perc)
            smoke:SetEndSize(0)
            smoke:SetRoll( math.Rand(0, 360) )
            smoke:SetRollDelta( math.Rand(-8, 8) * perc )
            smoke:SetColor( alpha, alpha, alpha )
            smoke:SetDieTime(math.Rand(0.25, 0.5))
        end
        self.NextEvent = (self.NextEvent or 0) - delta
    end
    emitter:Finish()

    self.Tick = (self.Tick or 0) + 1

    render.SetBlend(oldblend)

end