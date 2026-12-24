local o={}
local function cf(c) return {c:GetComponents()} end
local function v(x) return {x.X,x.Y,x.Z} end
local function p(d) local ok,r=pcall(function() return d end) return ok and r or nil end
for _,r in {"HeroRigs","VariantRigs"} do for _,m in game.ReplicatedStorage[r]:GetChildren() do
 local t={name=m.Name,folder=r,parts={},joints={},cloth={},attrs=m:GetAttributes(),other={}}
 for _,d in m:GetDescendants() do
  if d:IsA("BasePart") then
   local q={path=d:GetFullName(),parent=d.Parent.Name,pclass=d.Parent.ClassName,name=d.Name,class=d.ClassName,size=v(d.Size),cf=cf(d.CFrame),color=d.Color:ToHex(),tr=d.Transparency,shape=d:IsA("Part") and d.Shape.Name or nil,mat=d.Material.Name,at=d:GetAttributes(),meshes={},decals={}}
   if d:IsA("MeshPart") then q.mesh=d.MeshId q.tex=d.TextureID q.msize=v(d.MeshSize) q.ds=d.DoubleSided end
   for _,c in d:GetChildren() do
    if c:IsA("SpecialMesh") then table.insert(q.meshes,{type=c.MeshType.Name,mesh=c.MeshId,tex=c.TextureId,scale=v(c.Scale),offset=v(c.Offset),vc=v(c.VertexColor)})
    elseif c:IsA("DataModelMesh") then table.insert(q.meshes,{type=c.ClassName,scale=v(c.Scale),offset=v(c.Offset)})
    elseif c:IsA("Decal") then table.insert(q.decals,{class=c.ClassName,tex=c.Texture,face=c.Face.Name,color=c.Color3:ToHex(),tr=c.Transparency})
    elseif c:IsA("SurfaceAppearance") then table.insert(t.other,"SurfaceAppearance em "..d.Name) end end
   table.insert(t.parts,q)
  elseif d:IsA("JointInstance") or d:IsA("WeldConstraint") then table.insert(t.joints,{name=d.Name,class=d.ClassName,a=d.Part0 and d.Part0:GetFullName(),b=d.Part1 and d.Part1:GetFullName(),c0=d:IsA("JointInstance") and cf(d.C0) or nil,c1=d:IsA("JointInstance") and cf(d.C1) or nil})
  elseif d:IsA("Shirt") then t.cloth.shirt=d.ShirtTemplate elseif d:IsA("Pants") then t.cloth.pants=d.PantsTemplate elseif d:IsA("ShirtGraphic") then t.cloth.graphic=d.Graphic
  elseif d:IsA("BodyColors") or d:IsA("CharacterMesh") or d:IsA("ParticleEmitter") or d:IsA("Light") or d:IsA("Highlight") then table.insert(t.other,d.ClassName.." "..d.Name) end
 end table.insert(o,t) end end
return game:GetService("HttpService"):JSONEncode(o)
