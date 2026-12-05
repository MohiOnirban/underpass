# Remy appearance

The playable appearance comes from the Remy skin embedded in the user-supplied Mixamo capture `Bencao (1).fbx`. Its local source SHA-256 is `ad1aef69149f065aae609bf9ce62aa85a8e0041121bb4672b82cfb2b58ac9484`. Adobe permits royalty-free use of Mixamo characters and animations in video games. The FBX, accessory images, and fitted GLB are private build inputs and outputs. [Adobe Mixamo FAQ](https://helpx.adobe.com/creative-cloud/faq/mixamo-faq.html)

The fit carries over all seven visible pieces and uses the original UVs, embedded color, normals, and specular textures. The bake converts gloss to roughness and combines opacity with the color data for alpha-clipped hair and eyelashes. Remy's body, hands, eyes, clothing, hair, and shoes share the existing 53-joint gameplay rig. New morphs close the eyelids and lashes, direct the gaze, and tense the brow. The skin matches the original 34 animation names and samples. The separate capture library is installed by the private game build.

Run `sh tools/prepare_player_skin.sh` from the project root with Blender and ffmpeg available. An explicit source path and destination may also be passed. [Appearance builder](../../../tools/characters/remy/build.py)
