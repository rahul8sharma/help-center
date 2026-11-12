module WidgetHelper
  # Stroke icons for the widget, drawn on a 24x24 grid. Inline SVG, so they take the text colour.
  WIDGET_ICONS = {
    "home" => "M3.5 10.5 12 3.5l8.5 7V19a1.5 1.5 0 0 1-1.5 1.5h-4v-6h-6v6H5A1.5 1.5 0 0 1 3.5 19z",
    "ask" => "M10 3.5l1.6 4.4 4.4 1.6-4.4 1.6L10 15.5l-1.6-4.4L4 9.5l4.4-1.6zM17.5 13.5l.8 2.2 2.2.8-2.2.8-.8 2.2-.8-2.2-2.2-.8 2.2-.8z",
    "articles" => "M6.5 3.5h8l4 4v12a1 1 0 0 1-1 1h-11a1 1 0 0 1-1-1v-15a1 1 0 0 1 1-1zM14 3.5V8h4.5M8.5 12.5h7M8.5 16.5h5",
    "support" => "M4.5 5.5h15A1.5 1.5 0 0 1 21 7v10a1.5 1.5 0 0 1-1.5 1.5h-15A1.5 1.5 0 0 1 3 17V7a1.5 1.5 0 0 1 1.5-1.5zM3.5 7l8.5 6.5L20.5 7",
    "send" => "M12 19V5M5.5 11.5 12 5l6.5 6.5",
    "back" => "M15 5l-7 7 7 7",
    "chevron" => "M9.5 6l6 6-6 6",
    "check" => "M5 12.5l4.5 4.5L19 7.5"
  }.freeze

  def widget_icon(name, css = "size-5")
    tag.svg(tag.path(d: WIDGET_ICONS.fetch(name)), viewBox: "0 0 24 24", fill: "none", stroke: "currentColor", class: css,
      "stroke-width": 1.8, "stroke-linecap": "round", "stroke-linejoin": "round", aria: { hidden: true })
  end
end
