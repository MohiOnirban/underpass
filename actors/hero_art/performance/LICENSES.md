# Protagonist sidestep motion

The four side-travel clips adapt **Open Motion Project by ACCAD/The Ohio State University**, licensed under Creative Commons Attribution 3.0 Unported. The source takes are `Male1_B22_SideStepLeft.bvh` and `Male1_B23_SideStepRight.bvh` from `Male1_bvh.zip`. [Source and attribution](https://accad.osu.edu/research/motion-lab/mocap-system-and-data) · [CC BY 3.0 Unported](https://creativecommons.org/licenses/by/3.0/)

UNDERPASS selects the two support intervals, retimes them to the combat gait phase, closes each loop, removes travel, and retargets the captured poses to the civilian skeleton. The adaptation adjusts stride width and foot roll for the game boots and applies the established guard stance over the captured weight transfer. The donor retains the original clip names and timings.

The upstream archive SHA-256 is `1cd26aeac2ee7f20e3c0fe5082e633201bb136a714ae8f684a4f34c4421f4627`. Obtain it from ACCAD before rebuilding. [Male 1 BVH archive](https://accad.osu.edu/sites/accad.osu.edu/files/Male1_bvh.zip) · [Rebuild and comparison](../../../tools/characters/hero_performance/README.md)
