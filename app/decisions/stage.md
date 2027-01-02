| Chosen | Other options | Why |
|---|---|---|
| People as ordinary GLB meshes; three poses skinned on the CPU once at load, blended in the vertex shader | Skeletons per person; poses baked into a texture | No bones per frame, any number of people in one draw |
| All near people in one BatchedMesh, photo cut-outs in one InstancedMesh beyond 22 m (Medium) | One InstancedMesh per body and level | Two draws for the whole crowd |
| Crowd steps back from moving cars by a radial push in the shader | Collision with people | A car can never reach anybody, and it costs nothing in JavaScript |
| Stones generated in code (4 shapes, 3 levels), footprint equal to the collision radius | The old 104-triangle meshes | The old ones looked like dice; what you see is what you hit |
| Trees built in code from one leaf and bark atlas, cut-outs in the distance | Export of the old card meshes | Fuller crowns, fewer triangles, one draw per kind of distance |
| Static furniture merged per 160 m square, knockable posts, tyres and bales in one BatchedMesh | One object each | Few draws and distance culling for free |
| One painted atlas for banners, signs, numbers, cloth, planks and straw | A texture per sign | One material for everything organisers built |
| Lorries and motorbikes merged into one mesh | Instances | One draw; they never move |
| Posts, tyre stacks and bales are knocked over by the renderer, not listed as solids | Give them to the simulation | They must not stop a car |
| Engine, tyre and wind loops with the Godot mixing constants; splash, squeal, crackle, whoosh, chimes made in the browser | Record everything | Known good balance, small download |
| Ogg Opus, AAC (.m4a) only where Opus cannot play; loops padded with their own wrapped ends | One format; trimmed loops | Safari before 18.4 cannot play Ogg; padding hides codec edges |
| `cheer3` left out | Keep all crowd recordings | Its gliding voices could be heard as words; no transcription found speech in the others |
| Music quiet under a race, full in the menu, silent when paused | Music off in races | The brief asks for quietly ducked |
| A pace note that waited more than 1.4 s is dropped; at most two wait | Play all | Old notes mislead at 110 km/h |
