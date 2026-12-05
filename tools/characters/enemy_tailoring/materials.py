"""De-lit cloth fibers and scanned weave for the crossing's two enemy roles."""
from pathlib import Path
import subprocess

import bpy
import numpy as np
from textile import N, disperse, normalized, png, reference_detail, scan_pixels, smooth

SWATCHES = {
    'Jacket': (765,300,819,349),
    'Pants': (829,302,878,347),
    'Knit': (887,300,935,346),
    'Red': (167,366,218,402),
    'Webbing': (927,505,948,559),
    'Armor': (769,305,819,349),
    'Leather': (768,386,816,438),
    'Sole': (938,409,976,439),
    'Scarf': (269,499,327,565),
}

PALETTE = {
    'Jacket': ((64,58,45),(63,54,44),.87),
    'Pants': ((56,55,49),(53,55,50),.93),
    'Knit': ((47,46,43),(43,43,41),.94),
    'Red': ((92,43,41),(92,43,39),.93),
    'Webbing': ((71,64,48),(65,62,49),.92),
    'Armor': ((49,49,46),(45,47,46),.82),
    'Leather': ((60,51,44),(59,48,42),.78),
    'Sole': ((42,40,35),(45,42,36),.93),
    'Scarf': ((53,50,45),(50,48,43),.94),
}


def decode(path):
    raw = subprocess.check_output(['ffmpeg','-v','error','-i',str(path),'-f','rawvideo','-pix_fmt','rgb24','pipe:1'])
    return np.frombuffer(raw,dtype='uint8').reshape(1024,1536,3)


def fabric(mat, shader, images, strength=.64):
    nodes,links=mat.node_tree.nodes,mat.node_tree.links
    texture=nodes.new('ShaderNodeTexImage')
    texture.image=bpy.data.images.load(str(images[0]))
    links.new(texture.outputs['Color'],shader.inputs['Base Color'])
    texture=nodes.new('ShaderNodeTexImage')
    texture.image=bpy.data.images.load(str(images[1]))
    texture.image.colorspace_settings.name='Non-Color'
    normal=nodes.new('ShaderNodeNormalMap')
    normal.inputs['Strength'].default_value=strength
    links.new(texture.outputs['Color'],normal.inputs['Color'])
    links.new(normal.outputs[0],shader.inputs['Normal'])


def wardrobe(reference, scan_directory, output, heavy):
    output.mkdir(parents=True,exist_ok=True)
    sheet = decode(next(reference.glob('06_Enemy_Clothing*')))
    turnaround = decode(next(reference.glob('02_Standard*')))
    rng = np.random.default_rng(12724+heavy)
    luma=scan_pixels(scan_directory/'color.jpg').mean(axis=2)
    scan=normalized(luma-smooth(luma,3))
    scan_normal=scan_pixels(scan_directory/'normal.jpg')/127.5-1
    materials={}
    y,x=np.mgrid[0:N,0:N]
    for name, (standard,large,roughness) in PALETTE.items():
        if name=='Scarf' and heavy or name=='Armor' and not heavy:
            continue
        source=turnaround if name=='Scarf' else sheet
        photo,fiber=reference_detail(source,SWATCHES[name],1)
        white=rng.standard_normal((N,N))
        fiber=.62*fiber+.40*disperse(fiber,white)
        photo=disperse(photo,rng.standard_normal((N,N)))
        grain=normalized(smooth(white,1.2))
        cloudy=normalized(smooth(white,15))
        woven=name not in ('Leather','Sole')
        if woven:
            fiber=.61*fiber+.64*scan
        finish=2.8*fiber+1.2*grain+1.0*cloudy+1.5*photo
        dust=np.maximum(0,.45*photo+.22*cloudy+.15*grain-.51)
        if name=='Scarf':
            stripes=np.sign(np.cos(np.pi*((x//9)+(y//12)%2)))
            chevrons=np.cos(2*np.pi*(y+abs(x%46-23)*.8)/21)
            finish+=5.6*stripes*chevrons
        rgb=np.array(large if heavy else standard)[None,None,:]+finish[:,:,None]
        rgb+=np.array([6.2,4.9,3.2])[None,None,:]*dust[:,:,None]**1.2
        height=.31*fiber+.15*grain+.14*photo
        dx=(np.roll(height,-1,axis=1)-np.roll(height,1,axis=1))*.42
        dy=(np.roll(height,-1,axis=0)-np.roll(height,1,axis=0))*.42
        normal=np.stack((-dx,dy,np.ones_like(dx)),axis=-1)
        if woven:
            normal[:,:,:2]=normal[:,:,:2]*.67+scan_normal[:,:,:2]*.57
        normal/=np.linalg.norm(normal,axis=-1,keepdims=True)
        maps=[output/f'{name}-color.png', output/f'{name}-normal.png']
        png(maps[0],np.clip(rgb,0,255))
        png(maps[1],np.clip(127.5+127.5*normal,0,255))
        mat=bpy.data.materials.new(('Heavy ' if heavy else 'Standard ')+name)
        mat.use_nodes=True
        shader=mat.node_tree.nodes.get('Principled BSDF')
        shader.inputs['Roughness'].default_value=roughness
        fabric(mat,shader,maps)
        materials[name]=mat
    for name,color,roughness,metal in (
        ('Hardware',(101,89,73),.60,.68),('Seam',(93,82,67),.87,0),
        ('Laces',(79,69,55),.90,0),
    ):
        mat=bpy.data.materials.new(('Heavy ' if heavy else 'Standard ')+name)
        mat.use_nodes=True
        sh=mat.node_tree.nodes.get('Principled BSDF')
        sh.inputs['Base Color'].default_value=(*[(c/255)**2.2 for c in color],1)
        sh.inputs['Roughness'].default_value=roughness
        sh.inputs['Metallic'].default_value=metal
        materials[name]=mat
    return materials
