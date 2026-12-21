# name: base colour in sRGB, perceptual roughness, metallic, texture recipe, real-world metres/tile, emission
materials={
 'plaster':('c3b495',.84,0,'plaster',3.2), 'ivory':('c9b99d',.48,0,'stone',2.6),
 'limestone':('958873',.83,0,'stone',2.65),'stone2':('82796a',.76,0,'stone',2.3),'stone3':('a09680',.83,0,'stone',2.76),
 'marble':('bdb5a4',.32,0,'marble',2.7),'slate':('47494a',.43,.08,'marble',1.89),
 'gold':('cd9748',.28,.8,'metal',.68),'brass':('a77a3e',.37,.73,'metal',.78),'bronze':('624c35',.44,.71,'metal',.57),
 'walnut':('55301d',.38,0,'wood',1.95),'oak':('876038',.55,0,'wood',1.8),
 'carpet':('405451',.91,0,'cloth',1.1),'velvet':('601f1e',.92,0,'cloth',1.4),'upholstery':('c4b697',.8,0,'cloth',.87),
 'mirror':('9ea9b1',.106,.92,'metal',2.48),'glass':('244444',.14,.51,'metal',1.95),
 'black':('161617',.57,0,'stone',1),'paper':('d7c8aa',.75,0,'stone',.77),'green':('34493a',.66,0,'cloth',1.6),
 'blue':('2e4668',.6,0,'cloth',1.2),'red':('76281c',.54,0,'stone',.9),'crystal':('c8cecc',.13,.6,'',1),
 'iron':('3d3b38',.52,.72,'metal',.77),'steel':('8c9191',.35,.8,'metal',.88),'rust':('944829',.7,.4,'plaster',1.1),
 'tarp':('232327',.31,.1,'metal',.83),'cardboard':('9c744b',.84,0,'stone',.85),'ash':('33302b',.87,0,'stone',.98),
 'rag':('635e48',.98,0,'cloth',1.35),'wax':('bf9e69',.56,0,'stone',.5),'chalk':('dad4c9',.95,0,'plaster',.88),
 'moss':('43402b',.95,0,'plaster',1.7),'pitch':('301612',.51,0,'metal',.41),'leak':('554c38',.9,0,'plaster',1.8),
 'water':('181b1e',.16,.33,'',1),
 'glow':('ffd299',.41,0,'',1,8),'dim':('ff9e45',.43,0,'',1,2.2),'flame':('ffb34d',.32,0,'',1,18),
 'cold':('a3cdf9',.32,0,'',1,1.35)
}
for key,hexcode in zip('moon sapphire ice cobalt amber garnet pale'.split(),'bddeff 3266cc 659fe6 182e80 f4ae4c 9e233c ffebb3'.split()):
    materials[key]=(hexcode,.29,.16,'pane',.93,1.28)
