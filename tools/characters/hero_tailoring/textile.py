"""Make PBR textiles from small material-study crops and deterministic mill patterns."""
from pathlib import Path
import subprocess
import struct
import zlib

import bpy
import numpy as np

N = 512
y, x = np.mgrid[0:N, 0:N]
rng = np.random.default_rng(1458)


def png(path, pixels):
    def chunk(mark, data):
        return struct.pack('>I', len(data)) + mark + data + struct.pack('>I', zlib.crc32(mark + data) & 0xffffffff)
    h, w, c = pixels.shape
    raw = b''.join(b'\0'+r.tobytes() for r in pixels.astype('uint8'))
    path.write_bytes(b'\x89PNG\r\n\x1a\n' + chunk(b'IHDR',struct.pack('>IIBBBBB',w,h,8,2 if c==3 else 0,0,0,0)) + chunk(b'IDAT',zlib.compress(raw,8)) + chunk(b'IEND',b''))


def smooth(array, scale):
    fy=np.fft.fftfreq(array.shape[0])[:,None]
    fx=np.fft.rfftfreq(array.shape[1])[None,:]
    return np.fft.irfft2(np.fft.rfft2(array) * np.exp(-2*np.pi**2*scale**2*(fx*fx+fy*fy)), s=array.shape, axes=(0,1)).real


def normalized(array):
    return (array-array.mean()) / max(array.std(),1e-7)


def scan_pixels(path):
    decoded = subprocess.check_output(['ffmpeg','-v','error','-i',str(path),'-vf',
                                       f'scale={N}:{N}','-f','rawvideo','-pix_fmt','rgb24','pipe:1'])
    return np.frombuffer(decoded,dtype='uint8').reshape(N,N,3).astype(float)


def preview_crop(sheet, box):
    """Use study coordinates while sampling the original 1536 × 1024 image."""
    height,width=sheet.shape[:2]
    x0,y0,x1,y1=box
    return sheet[round(y0*height/667):round(y1*height/667),
                 round(x0*width/1000):round(x1*width/1000)]


def sample_row(array, image_x, image_y):
    x0 = np.floor(image_x).astype(int)
    y0 = np.floor(image_y).astype(int)
    x1 = np.minimum(x0+1,array.shape[1]-1)
    y1 = np.minimum(y0+1,array.shape[0]-1)
    tx = image_x - x0
    ty = image_y - y0
    return ((1-tx)*(1-ty)*array[y0,x0]+tx*(1-ty)*array[y0,x1]
            +(1-tx)*ty*array[y1,x0]+tx*ty*array[y1,x1])


def resize_patch(patch, repeat=1):
    iy = np.arange(N)/(N-1)
    ix = np.arange(N)/(N-1)
    if repeat!=1:
        ix=1-abs((ix*2*repeat)%2-1)
        iy=1-abs((iy*2*repeat)%2-1)
    return sample_row(patch, ix[None,:]*(patch.shape[1]-1),
                      iy[:,None]*(patch.shape[0]-1))


def reference_detail(sheet, box, repeat):
    patch = preview_crop(sheet,box).astype(float)
    luminance = patch @ np.array([.2126,.7152,.0722])
    # Subtract the broad lighting gradient before extracting detail. Keep the
    # gentle crease-scale range in roughness and normals as well as the albedo.
    mirror = np.pad(luminance,((18,18),(18,18)),mode='reflect')
    broad = smooth(mirror,13)[18:-18,18:-18]
    material = luminance-broad
    detail = normalized(material)
    fibers = normalized(material-smooth(material,1.5))
    return resize_patch(np.clip(detail,-2.9,3.4),repeat), resize_patch(fibers,repeat)


def disperse(pattern, white):
    # Transfer the frequency and direction of the source fibers while
    # dispersing the positions of recognizable creases on broad panels.
    spectrum = np.abs(np.fft.rfft2(pattern-pattern.mean()))
    phase = np.fft.rfft2(white)
    distributed = np.fft.irfft2(spectrum*phase/np.maximum(abs(phase),1e-7),s=pattern.shape,axes=(0,1))
    return np.clip(normalized(distributed),-2.9,3.4)


def build_materials(refdir, out, scan_dir):
    src=next(Path(refdir).glob('03_Clothing*'))
    # Coordinates are in the 1000-pixel-wide material study used while drafting.
    samples={
        'drill':(15,592,83,660), 'knit':(121,580,183,649), 'olive':(208,584,275,648),
        'canvas':(307,579,375,649), 'hide':(403,584,474,654), 'web':(749,588,800,650)}
    decoded=subprocess.check_output(['ffmpeg','-v','error','-i',str(src),'-f','rawvideo','-pix_fmt','rgb24','pipe:1'])
    sheet=np.frombuffer(decoded,dtype='uint8').reshape(1024,1536,3)
    details = {
        'Shell': (878,218,929,263),
        'Hood': (860,143,978,191),
        'Trousers': (641,430,721,529),
        'Satchel': (776,314,859,339),
        'Leather': (760,502,822,528),
        'Shell pocket': (899,221,938,258),
        'Cargo pocket': (914,351,983,400),
        'Satchel flap': (778,307,867,342),
        'Toe cap': (753,501,826,531),
    }
    aligned = {'Shell pocket','Cargo pocket','Satchel flap','Toe cap'}
    scan_luma = scan_pixels(Path(scan_dir)/'color.jpg').mean(axis=2)
    scan_fiber = normalized(scan_luma - smooth(scan_luma,3))
    scan_normal = scan_pixels(Path(scan_dir)/'normal.jpg')/127.5-1
    shader_inputs={}
    families={
        'Shell': ('drill',(54,50,46),.87,.52),
        'Hood': ('drill',(56,54,51),.93,.42),
        'Pullover': ('knit',(49,47,44),.94,.42),
        'Trousers': ('olive',(78,74,55),.94,.52),
        'Satchel': ('canvas',(82,71,53),.93,.73),
        'Webbing': ('web',(86,74,55),.91,.52),
        'Leather': ('hide',(63,50,41),.74,.68),
        'Outsole': ('hide',(48,44,36),.93,.45),
        'Shell pocket': ('drill',(54,50,46),.86,.70),
        'Cargo pocket': ('olive',(78,74,55),.93,.65),
        'Satchel flap': ('canvas',(82,71,53),.89,.72),
        'Toe cap': ('hide',(63,50,41),.69,.78),
    }
    for family,(sample,target,rough,wear) in families.items():
        macro, coarse_fiber = reference_detail(sheet,details.get(family,samples[sample]),1)
        if family=='Satchel flap':
            macro,coarse_fiber = macro[::-1],coarse_fiber[::-1]
        _, fiber = reference_detail(sheet,samples[sample],3 if sample in ('drill','web') else 2)
        scanned = sample in ('drill','olive','canvas')
        if scanned:
            fiber = .55*fiber + .67*scan_fiber
        white=rng.standard_normal((N,N))
        if family not in aligned:
            macro=disperse(macro,rng.standard_normal((N,N)))
            coarse_fiber=disperse(coarse_fiber,rng.standard_normal((N,N)))
        elif family=='Shell pocket':
            macro=.62*macro+.38*disperse(macro,white)
        grain=normalized(smooth(white,1.2))
        marbling=normalized(smooth(white,15))
        low=normalized(smooth(white,53))
        # Pale particles ground into exposed folds and the grain of the leather.
        dust=np.maximum(0,macro*.66+marbling*.30+grain*.12-.45)
        pigments=3.15*fiber+1.32*grain+1.10*low+1.8*marbling
        patch_contrast = 3.4 if family in aligned else 2.25
        pigments+=patch_contrast*macro+1.10*coarse_fiber
        color=np.array(target)[None,None,:]+pigments[:,:,None]
        chalk=np.array([13,10,7]) if sample=='hide' else np.array([7.8,5.9,3.5])
        color+=wear*(dust**1.25)[:,:,None]*chalk
        crease_relief = .28 if family in aligned else .15
        height = fiber*.34 + grain*.15 + coarse_fiber*.24 + macro*crease_relief
        dx=(np.roll(height,-1,axis=1)-np.roll(height,1,axis=1))*.51
        dy=(np.roll(height,-1,axis=0)-np.roll(height,1,axis=0))*.51
        normal=np.stack((-dx,dy,np.ones_like(dx)),axis=-1)
        if scanned:
            normal[:,:,:2] = normal[:,:,:2]*.63+scan_normal[:,:,:2]*.51
        normal/=np.linalg.norm(normal,axis=-1,keepdims=True)
        roughness = rough + .023*grain - .033*macro + .026*dust
        packed=np.stack((np.full_like(grain,255),np.clip(roughness*255,0,255),np.zeros_like(grain)),axis=-1)
        paths=[]
        for suffix,array in [('albedo',color),('normal',127.5+127.5*normal),('orm',packed)]:
            p=Path(out)/f'{family}_{suffix}.png'
            png(p,np.clip(array,0,255))
            paths.append(p)
        mat=bpy.data.materials.new('Crossing • '+family)
        mat.use_nodes=True
        shader=mat.node_tree.nodes.get('Principled BSDF')
        shader.inputs['Roughness'].default_value=rough
        for path,socket in zip(paths,['Base Color','Normal','Roughness']):
            img=bpy.data.images.load(str(path))
            if socket!='Base Color':
                img.colorspace_settings.name='Non-Color'
            node=mat.node_tree.nodes.new('ShaderNodeTexImage')
            node.image=img
            port=node.outputs['Color']
            if socket=='Normal':
                normal_node=mat.node_tree.nodes.new('ShaderNodeNormalMap')
                normal_node.inputs['Strength'].default_value=.88
                mat.node_tree.links.new(port,normal_node.inputs['Color'])
                port=normal_node.outputs['Normal']
            if socket=='Roughness':
                split=mat.node_tree.nodes.new('ShaderNodeSeparateColor')
                mat.node_tree.links.new(port,split.inputs[0]);port=split.outputs[1]
                mat.node_tree.links.new(split.outputs[2],shader.inputs['Metallic'])
            mat.node_tree.links.new(port,shader.inputs[socket])
        links = mat.node_tree.links
        nodes = mat.node_tree.nodes
        base = shader.inputs['Base Color']
        color = base.links[0].from_socket
        multiply = nodes.new('ShaderNodeMixRGB')
        multiply.blend_type = 'MULTIPLY'
        multiply.inputs[0].default_value = 1.0
        previous = nodes.new('ShaderNodeVertexColor')
        previous.layer_name = 'Wear'
        links.new(color,multiply.inputs[1])
        links.new(previous.outputs['Color'],multiply.inputs[2])
        links.new(multiply.outputs[0],base)
        shader_inputs[family]=mat
    for name,target,rough,metal in [('Seam',(81,75,66),.90,0),('Waxed cord',(72,63,51),.87,0),
                                        ('Brass',(102,91,73),.52,.68),('Edge',(47,45,42),.86,0),
                                        ('Stitch',(110,100,83),.94,0),('Fuzz',(100,91,77),.97,0),('Heel dust',(83,74,62),.91,0)]:
        mat=bpy.data.materials.new('Crossing • '+name)
        mat.use_nodes=True
        sh=mat.node_tree.nodes.get('Principled BSDF')
        sh.inputs['Base Color'].default_value=(*[(c/255)**2.2 for c in target],1)
        sh.inputs['Roughness'].default_value=rough
        sh.inputs['Metallic'].default_value=metal
        shader_inputs[name]=mat
    return shader_inputs
