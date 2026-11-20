# Run with the KLayout GUI engine in offscreen mode; see render_layout.sh.
import pya
import os
app = pya.Application.instance()
window = app.main_window()
cellview = window.load_layout(os.environ['LAYOUT_GDS'], 0)
view = cellview.view()
view.load_layer_props('/pdk/sky130A/libs.tech/klayout/tech/sky130A.lyp')
view.max_hier()
view.zoom_fit()
# Isolate routing metals so wires and power straps remain visible.
view.set_config('background-color', '#101820')
view.set_config('grid-visible', 'false')
view.set_config('text-visible', 'false')
colors = {68: 0x4FC3F7, 69: 0xFFB74D, 70: 0x81C784, 71: 0xCE93D8, 72: 0xEF9A9A}
layer = view.begin_layers()
while not layer.at_end():
    props = layer.current()
    props.visible = props.source_layer in colors and props.source_datatype == 20
    if props.visible:
        props.fill_color = colors[props.source_layer]
        props.frame_color = colors[props.source_layer]
    view.set_layer_properties(layer, props)
    layer.next()
view.save_image('/work/reports/layout.png', 1600, 1600)
app.exit(0)
