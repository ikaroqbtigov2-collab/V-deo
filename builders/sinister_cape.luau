-- Sinister's own cape as one piece with bones, moved by CapeController (attribute Net = "SinisterNet"). Edit mode only.
-- 1. put models/sinister_cape.bin in ServerStorage.SinCapeData (base64 of zstd, StringValues "01", "02"... of 60000 letters)
-- 2. capeMesh() builds the EditableMesh; put(part, centre, Net, rig) hangs the piece on the torso and takes the hard cape away
-- 3. NOT SENT YET: the mesh goes to the owner's account only with their OK:
--    A:CreateAssetAsync(m, Enum.AssetType.Mesh, { Name, Description, CreatorId, CreatorType }) inside task.spawn,
--    then A:CreateMeshPartAsync(Content.fromUri("rbxassetid://<id>")) and put(...) on ReplicatedStorage.VariantRigs.Sinister
local A=game:GetService("AssetService") local E=game:GetService("EncodingService")
local PICTURE="rbxassetid://133931743944542"
local function capeMesh()
 local t={} for i=1,99 do local v=game.ServerStorage.SinCapeData:FindFirstChild(string.format("%02d",i)) if not v then break end t[i]=v.Value end
 local b=E:DecompressBuffer(E:Base64Decode(buffer.fromstring(table.concat(t))),Enum.CompressionAlgorithm.Zstd)
 local nv,nf=buffer.readu32(b,0),buffer.readu32(b,4)
 local centre=Vector3.new(buffer.readf32(b,8),buffer.readf32(b,12),buffer.readf32(b,16))
 local Net=(require(game.ReplicatedStorage.Shared.Combat.SinisterNet) :: any)
 local m=A:CreateEditableMesh()
 local ids={m:AddBone({Name="Mantle",CFrame=CFrame.identity,Virtual=false})}
 for n=Net.COLS*Net.PINNED+1,#Net.REST do ids[#ids+1]=m:AddBone({Name=`Cape{n}`,CFrame=CFrame.new(Net.REST[n]-centre),ParentId=ids[1],Virtual=false}) end
 local p=20 local q=p+nv*6 local u=q+nv*3 local bo=u+nv*8 local w=bo+nv*4 local f=w+nv*4
 local V,N,U=table.create(nv),table.create(nv),table.create(nv)
 for i=0,nv-1 do
  V[i]=m:AddVertex(Vector3.new(buffer.readi16(b,p+i*6),buffer.readi16(b,p+i*6+2),buffer.readi16(b,p+i*6+4))*(3/32767))
  N[i]=m:AddNormal(Vector3.new(buffer.readi8(b,q+i*3),buffer.readi8(b,q+i*3+1),buffer.readi8(b,q+i*3+2)).Unit)
  U[i]=m:AddUV(Vector2.new(buffer.readf32(b,u+i*8),buffer.readf32(b,u+i*8+4)))
  local bs,ws,sum={}, {},0
  for k=0,3 do local x=buffer.readu8(b,w+i*4+k) if x>0 then table.insert(bs,ids[buffer.readu8(b,bo+i*4+k)+1]) table.insert(ws,x) sum+=x end end
  for k=1,#ws do ws[k]/=sum end
  m:SetVertexBones(V[i],bs) m:SetVertexBoneWeights(V[i],ws)
 end
 local bad=0
 for i=0,nf-1 do local a,d,e=buffer.readu16(b,f+i*6),buffer.readu16(b,f+i*6+2),buffer.readu16(b,f+i*6+4)
  local ok,t=pcall(function() return m:AddTriangle(V[a],V[d],V[e]) end)
  if ok and t then m:SetFaceNormals(t,{N[a],N[d],N[e]}) m:SetFaceUVs(t,{U[a],U[d],U[e]}) else bad+=1 end end
 return m,centre,Net,nf,bad
end
-- the piece, with its bones, held by the torso of `r`, in the place of the hard one
local function put(p,centre,Net,r)
 p.Name="Mantle" p.Material=Enum.Material.SmoothPlastic p.Color=Color3.new(1,1,1) p.TextureID=PICTURE p.DoubleSided=true
 p.CanCollide=false p.CanQuery=false p.CanTouch=false p.Massless=true p.Anchored=r.Torso.Anchored
 p:SetAttribute("Costume",true) p:SetAttribute("Net","SinisterNet") p:AddTag("Cape") p.CFrame=r.Torso.CFrame*CFrame.new(centre)
 for _,d in p:GetChildren() do d:Destroy() end
 local root=Instance.new("Bone") root.Name="Mantle" root.Parent=p
 for n=Net.COLS*Net.PINNED+1,#Net.REST do local b=Instance.new("Bone") b.Name=`Cape{n}` b.CFrame=CFrame.new(Net.REST[n]-centre) b.Parent=root end
 local w=Instance.new("Weld") w.Name="Hold" w.Part0=r.Torso w.Part1=p w.C0=CFrame.new(centre) w.Parent=p
 local old=r:FindFirstChild("Accessory (Meshes/Mark Cape (2))") if old then old:Destroy() end
 p.Parent=r return p
end
return capeMesh, put
