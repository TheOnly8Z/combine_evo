AddCSLuaFile()

SWEP.Base = "cmbevo_base"

-- Not a functional weapon!
SWEP.PrintName = "Ordinal Radio"

SWEP.WorldModel = "models/weapons/w_slam.mdl"
SWEP.HoldType = "normal"

SWEP.Primary.Damage = 0
SWEP.Primary.Num = 1
SWEP.Primary.Cone = 0
SWEP.Primary.Delay = 1

SWEP.Primary.ClipSize = 1
SWEP.Primary.DefaultClip = 1

function SWEP:PrimaryAttack()
    self:SetNextPrimaryFire(CurTime() + 1)
end