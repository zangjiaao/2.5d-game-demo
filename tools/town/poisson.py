"""Editable Geometry Nodes distance mask. Export evaluated vertices, never guesses."""
import bpy


def planes(name, rects):
    vertices, faces = [], []
    for x0, z0, x1, z1 in rects:
        i = len(vertices)
        vertices.extend([(x0,-z0,0), (x0,-z1,0), (x1,-z1,0), (x1,-z0,0)])
        faces.append((i, i+1, i+2, i+3))
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(vertices, [], faces)
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    return obj


def sample(config, zones, path):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    field = planes("Plantable", [config["bounds"]])
    mask = planes("Keep clear", zones)
    mask.display_type = "WIRE"
    mask.hide_render = True
    tree = bpy.data.node_groups.new("Street | Poisson clearance", "GeometryNodeTree")
    for direction in ("INPUT", "OUTPUT"):
        tree.interface.new_socket(name="Geometry", in_out=direction, socket_type="NodeSocketGeometry")
    field.modifiers.new("Street scatter", "NODES").node_group = tree

    def node(kind, x, y=0):
        n = tree.nodes.new(kind)
        n.location = (x, y)
        return n

    link = tree.links.new
    source = node("NodeGroupInput", -650)
    scatter = node("GeometryNodeDistributePointsOnFaces", -410)
    scatter.distribute_method = "POISSON"
    scatter.inputs["Seed"].default_value = config["seed"]
    scatter.inputs["Distance Min"].default_value = 1.45
    scatter.inputs["Density Max"].default_value = 1.4
    link(source.outputs[0], scatter.inputs["Mesh"])
    info = node("GeometryNodeObjectInfo", -650, -440)
    info.inputs["Object"].default_value = mask
    proximity = node("GeometryNodeProximity", -410, -440)
    proximity.target_element = "FACES"
    link(info.outputs["Geometry"], proximity.inputs[0])
    compare = node("ShaderNodeMath", -170, -370)
    compare.operation = "LESS_THAN"
    compare.inputs[1].default_value = min(p["radius"] for p in config["vegetation"].values()) + .15
    link(proximity.outputs["Distance"], compare.inputs[0])
    delete = node("GeometryNodeDeleteGeometry", 50)
    delete.domain = "POINT"
    link(scatter.outputs["Points"], delete.inputs["Geometry"])
    link(compare.outputs[0], delete.inputs["Selection"])
    vertices = node("GeometryNodePointsToVertices", 270)
    link(delete.outputs[0], vertices.inputs["Points"])
    link(vertices.outputs[0], node("NodeGroupOutput", 500).inputs[0])
    evaluated = field.evaluated_get(bpy.context.evaluated_depsgraph_get())
    points = [(v.co.x, -v.co.y) for v in evaluated.data.vertices]
    bpy.ops.wm.save_as_mainfile(filepath=str(path))
    return points
