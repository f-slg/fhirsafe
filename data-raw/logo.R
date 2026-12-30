# Hexágono de fhirsafe, de la misma familia que el de fhirviews.
# Rscript data-raw/logo.R genera man/figures/logo.png (necesita la fuente Inter).

library(grid)

fondo  <- "#3B6B1E"
dorado <- "#FDBF2D"
blanco <- "#FFFFFF"

llaves <- function(x, y, ancho = 122, alto = 260) {
  # Dos llaves dibujadas con curvas, para no depender de una fuente.
  for (s in c(-1, 1)) {
    a <- ancho / 2; h <- alto / 2
    curva <- rbind(c(a - 34, h), c(a, h), c(a, h - 12), c(a, h - 44), c(a, 44),
                   c(a, 14), c(a + 12, 0), c(a + 40, 0), c(a + 12, 0),
                   c(a, -14), c(a, -44), c(a, -(h - 44)), c(a, -(h - 12)),
                   c(a, -h), c(a - 34, -h))
    grid.xspline(x + s * curva[, 1], y + curva[, 2], shape = c(0, rep(0.6, 6), 0, rep(0.6, 6), 0),
                 default.units = "native",
                 gp = gpar(col = blanco, lwd = 34 * escala, lineend = "butt", linejoin = "round"))
  }
}

dir.create("man/figures", showWarnings = FALSE, recursive = TRUE)
png("man/figures/logo.png", width = 1040, height = 1200, bg = "transparent", type = "cairo")
escala <- 96 / 72  # lwd 1 = 1/96 de pulgada; el dispositivo va a 72 ppp
grid.newpage()
pushViewport(viewport(xscale = c(0, 1040), yscale = c(0, 1200)))
ang <- pi / 2 + (0:5) * pi / 3
grid.polygon(520 + 596 * cos(ang), 600 + 596 * sin(ang), default.units = "native", gp = gpar(fill = dorado, col = NA))
grid.polygon(520 + 566 * cos(ang), 600 + 566 * sin(ang), default.units = "native", gp = gpar(fill = fondo, col = NA))

# Ícono: un recurso FHIR protegido con un candado
llaves(520, 760, ancho = 350)
arco <- seq(0, pi, length.out = 60)
grid.lines(520 + c(52, 52 * cos(arco), -52), c(770, 818 + 52 * sin(arco), 770),
           default.units = "native", gp = gpar(col = blanco, lwd = 26 * escala, lineend = "butt"))
grid.roundrect(520, 722, 178, 132, default.units = "native", r = unit(18, "points"),
               gp = gpar(fill = dorado, col = NA))
grid.circle(520, 734, 17, default.units = "native", gp = gpar(fill = fondo, col = NA))
grid.rect(520, 706, 15, 46, default.units = "native", gp = gpar(fill = fondo, col = NA))

grid.text("fhirsafe", 520, 455, default.units = "native",
          gp = gpar(col = blanco, fontfamily = "Inter", fontface = "bold", fontsize = 178))
grid.text("FHIR privacy in R", 520, 318, default.units = "native",
          gp = gpar(col = blanco, fontfamily = "Inter", fontface = "bold", fontsize = 60))
invisible(dev.off())
