require 'cairo'

function conky_draw_image()
    if conky_window == nil then return end

    local winW = conky_window.width
    local winH = conky_window.height

    local cs = conky_surface()
    if not cs then return end
    local cr = cairo_create(cs)

    local img_path = "~/.config/conky/hybrid/weather_mini.png"
    local image = cairo_image_surface_create_from_png(img_path)

    local imgW = cairo_image_surface_get_width(image)
    local imgH = cairo_image_surface_get_height(image)

    local offsetX = (winW - imgW) / 2
    local offsetY = (winH - imgH) / 2

    cairo_set_source_surface(cr, image, offsetX, offsetY)
    cairo_paint(cr)

    cairo_destroy(cr)
end
