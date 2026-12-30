"""Street life and expedition equipment. Blender -Y faces the player."""

LIFE = dict(laundry="晾衣架", firewood="柴薪架", handcart="木板手推车", stall="条纹棚摊")
GEAR = dict(reel="放绳架", picks="探镐架", beacon="引路线灯", cage="吊运货笼")


def build(item):
    key = item.key
    box, drum = item.box, item.drum
    wood, trim, metal = "wood", "wood_dark", "iron"

    def posts(x, y, height):
        for side in (-x, x):
            box(trim, (side,y,height/2), (.115,.115,height))
            box(metal, (side,y,.105), (.15,.15,.21))

    if key == "laundry":
        posts(1.46, 0, 2.04)
        for x in (-1.46,1.46):
            box(wood, (x,0,.065), (.24,.8,.13))
        drum(trim, (0,0,1.88), .023,.023,3.14,(0,90,0))
        for i, h in enumerate((.76,1.07,.65,.89)):
            x = (i-1.5)*.68
            box("plaster", (x,0,1.89-h/2), (.58,.045,h))
            for dx in (-.21,.21):
                box(wood, (x+dx,0,1.89), (.04,.072,.14))
            for offset in (.06,.13):
                box("roof", (x,0,1.89-h+offset), (.59,.052,.039))
    elif key == "firewood":
        for x in (-.66,.66):
            box(trim,(x,0,.085),(.15,1.18,.17))
            for y in (-.53,.53):
                box(wood,(x,y,.42),(.12,.1,.84))
        for row in range(4):
            for j in range(5-row):
                y = (j-(4-row)/2)*.207
                length = 1.73+.08*((row+j)%3)
                drum(trim,(0,y,.273+row*.179),.104,.104,length,(0,90,0),12)
                for x in (-length/2,length/2):
                    drum(wood,(x,y,.273+row*.179),.083,.083,.016,(0,90,0))
    elif key == "handcart":
        box(wood,(0,0,.57),(1.42,.83,.13))
        for y in (-.36,.36):
            box(trim,(.46,y,.46),(2.58,.1,.11))
            box(trim,(.63,y,.23),(.11,.11,.46))
            for x in (-.64,.64):
                box(trim,(x,y,.87),(.1,.1,.65))
            for z in (.75,1.02):
                box(wood,(0,y,z),(1.4,.07,.2))
        for z in (.75,1.02):
            box(wood,(-.68,0,z),(.07,.76,.2))
        drum(metal,(-.26,0,.43),.078,.078,1.29,(90,0,0))
        for y in (-.53,.53):
            drum(metal,(-.26,y,.43),.43,.43,.085,(90,0,0),16)
            drum(wood,(-.26,y,.43),.39,.39,.1,(90,0,0),16)
            for angle in range(0,180,45):
                box(trim,(-.26,y,.43),(.07,.119,.76),(0,angle,0))
    elif key == "stall":
        for y in (-.49,.49):
            posts(1.17,y,2.24+y*.26)
        box(wood,(0,0,.45),(2.32,.97,.9))
        box(trim,(0,0,.94),(2.61,1.24,.1))
        for i in range(9):
            x = (i-4)*.31
            mat = "roof" if i%2 else "plaster"
            box(mat,(x,0,2.27),(.31,1.62,.08),(15,0,0))
            box(mat,(x,-.77,1.96),(.31,.06,.21))
        for x in (-.78,0,.78):
            box(trim,(x,0,1.055),(.7,.67,.13))
            for dx in (-.21,0,.21):
                for y in (-.17,.08):
                    drum("roof" if x else "plaster",(x+dx,y,1.21),.105,.075,.18)
    elif key == "reel":
        posts(.65,0,1.26)
        for x in (-.65,.65):
            box(wood,(x,0,.07),(.24,1.08,.14))
        drum(metal,(0,0,.78),.07,.07,1.72,(0,90,0))
        for x in (-.51,.51):
            drum(trim,(x,0,.78),.51,.51,.09,(0,90,0),16)
        for i in range(13):
            drum(wood,((i-6)*.072,0,.78),.395,.365,.072,(0,90,0),16)
        box(metal,(.84,0,.93),(.06,.08,.37))
        drum(wood,(.96,0,1.08),.055,.055,.26,(0,90,0))
    elif key == "picks":
        posts(.94,0,1.45)
        box(trim,(0,0,.08),(2.08,.69,.16))
        box(wood,(0,0,1.22),(2,.14,.18))
        for x in (-.62,0,.62):
            drum(wood,(x,-.1,.81),.049,.045,1.32)
            box(metal,(x,-.1,1.39),(.21,.15,.14))
            for sign in (-1,1):
                drum(metal,(x+sign*.17,-.1,1.35),.071,.013,.225,(0,sign*107,0))
    elif key == "beacon":
        drum("stone_dark",(0,0,.22),.35,.24,.44)
        drum(trim,(0,0,1.02),.134,.09,1.36)
        for z in (.62,.83,1.04):
            drum("plaster",(0,0,z),.138,.138,.089)
        drum(metal,(0,0,1.7),.28,.28,.12)
        box("lantern_glass",(0,0,1.99),(.33,.33,.48),fit=True)
        for x in (-.154,.154):
            for y in (-.154,.154):
                box(metal,(x,y,1.99),(.04,.04,.5))
        drum(metal,(0,0,2.35),.37,.067,.28, sides=8)
    elif key == "cage":
        for z in (.09,1.16):
            box(trim,(0,0,z),(1.47,1.13,.18))
        for y in (-.49,.49):
            for i in range(-3,4):
                box(metal,(i*.22,y,.62),(.07,.07,1.1))
            for sign in (-1,1):
                box(metal,(sign*.32,y,1.52),(.063,.073,.92),(0,-sign*47,0))
        for x in (-.66,.66):
            for y in (-.25,0,.25):
                box(metal,(x,y,.62),(.07,.07,1.1))
        drum(metal,(0,0,1.84),.086,.086,1.13,(90,0,0))
        item.info["sockets"]["Lift"] = [0,1.84,0]
