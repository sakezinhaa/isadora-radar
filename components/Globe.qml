import QtQuick
import QtQuick.Controls

// Low-cost orthographic globe: geodata is converted to unit vectors once,
// then each frame uses a cached rotation matrix and a few Canvas paths.
Item {
  id: root
  property var live: null
  property var timezonePoints: []
  property string timezone: "America/Belem"
  property real initialZoom: 1
  property string selectedTimezone: ""
  property string countdownText: "SEM LIVE"
  property bool autoRotate: true
  property bool active: false
  property real rotationSpeed: 4
  property real zoom: 1
  property real longitude: -45
  property real latitude: -8
  property bool dragging: false
  property var coastlines: []
  property var timezoneBoundaries: []
  property var coastUnits: []
  property var boundaryUnits: []
  property var cityUnits: []
  property var gridUnits: []

  function clamp(v, lo, hi) { return Math.max(lo, Math.min(hi, v)) }
  function toUnit(latDeg, lonDeg) {
    var lat = latDeg * Math.PI / 180, lon = lonDeg * Math.PI / 180
    var c = Math.cos(lat)
    return [c * Math.sin(lon), Math.sin(lat), c * Math.cos(lon)]
  }
  function unitPaths(paths) {
    var result = []
    for (var p = 0; p < paths.length; ++p) {
      var coords = paths[p], units = []
      for (var i = 0; i + 1 < coords.length; i += 2) {
        var u = toUnit(coords[i + 1], coords[i])
        units.push(u[0], u[1], u[2])
      }
      if (units.length >= 6) result.push(units)
    }
    return result
  }
  function cityVectors(points) {
    var result = []
    for (var i = 0; i < points.length; ++i) {
      var p = points[i], u = toUnit(p.latitude, p.longitude)
      result.push({ name: p.name, timezone: p.timezone, x: u[0], y: u[1], z: u[2] })
    }
    return result
  }
  function buildGrid() {
    var paths = []
    for (var lat = -60; lat <= 60; lat += 30) {
      var parallel = []
      for (var lon = -180; lon <= 180; lon += 4) parallel.push(lon, lat)
      paths.push(parallel)
    }
    for (var meridian = -180; meridian < 180; meridian += 30) {
      var meridianPath = []
      for (var latitude = -90; latitude <= 90; latitude += 4) meridianPath.push(meridian, latitude)
      paths.push(meridianPath)
    }
    root.gridUnits = unitPaths(paths)
  }
  function timeFor(zone) {
    if (root.live && (root.live.status === "live" || root.live.isLive)) return "AO VIVO"
    var times = root.live && root.live.timezoneTimes ? root.live.timezoneTimes : []
    for (var i = 0; i < times.length; ++i) if (times[i].timezone === zone) return times[i].localTime
    return "AGUARDANDO"
  }
  function drawUnitPaths(ctx, paths, side, cx, cy, crx, srx, cry, sry, color, lineWidth) {
    ctx.beginPath()
    for (var pathIndex = 0; pathIndex < paths.length; ++pathIndex) {
      var path = paths[pathIndex], started = false
      for (var i = 0; i + 2 < path.length; i += 3) {
        var x = cry * path[i] + sry * path[i + 2]
        var rz = -sry * path[i] + cry * path[i + 2]
        var y = crx * path[i + 1] - srx * rz
        var depth = srx * path[i + 1] + crx * rz
        if (depth > 0.015) {
          var px = cx + x * side, py = cy - y * side
          if (!started) { ctx.moveTo(px, py); started = true } else ctx.lineTo(px, py)
        } else started = false
      }
    }
    ctx.strokeStyle = color
    ctx.lineWidth = lineWidth
    ctx.lineJoin = "round"
    ctx.stroke()
  }
  function nearestCity(x, y) {
    var side = Math.min(width, height) * 0.43 * zoom, cx = width/2, cy = height/2
    var rx = latitude * Math.PI/180, ry = longitude * Math.PI/180
    var crx = Math.cos(rx), srx = Math.sin(rx), cry = Math.cos(ry), sry = Math.sin(ry)
    var best = null, bestDistance = 46*46
    for (var i = 0; i < cityUnits.length; ++i) {
      var p = cityUnits[i], gx = cry*p.x + sry*p.z, rz = -sry*p.x + cry*p.z
      var gy = crx*p.y - srx*rz, depth = srx*p.y + crx*rz
      if (depth <= 0.015) continue
      var dx = cx + gx*side - x, dy = cy - gy*side - y, d2 = dx*dx + dy*dy
      if (d2 < bestDistance) { bestDistance = d2; best = p }
    }
    return best
  }

  onCoastlinesChanged: { coastUnits = unitPaths(coastlines); globeCanvas.requestPaint() }
  onTimezoneBoundariesChanged: { boundaryUnits = unitPaths(timezoneBoundaries); globeCanvas.requestPaint() }
  onTimezonePointsChanged: { cityUnits = cityVectors(timezonePoints); globeCanvas.requestPaint() }
  Component.onCompleted: buildGrid()

  Canvas {
    id: globeCanvas
    anchors.fill: parent
    renderTarget: Canvas.Image
    antialiasing: true
    onPaint: {
      var ctx = getContext("2d")
      ctx.reset()
      var side = Math.min(width, height) * 0.43 * root.zoom
      var cx = width / 2, cy = height / 2
      if (side <= 0) return
      var rx = root.latitude * Math.PI/180, ry = root.longitude * Math.PI/180
      var crx = Math.cos(rx), srx = Math.sin(rx), cry = Math.cos(ry), sry = Math.sin(ry)
      ctx.save()
      ctx.beginPath(); ctx.arc(cx, cy, side, 0, Math.PI * 2); ctx.clip()
      var glow = ctx.createRadialGradient(cx-side*.35, cy-side*.48, side*.05, cx, cy, side*1.2)
      glow.addColorStop(0, "#2b1840"); glow.addColorStop(.75, "#160e23"); glow.addColorStop(1, "#090710")
      ctx.fillStyle = glow; ctx.fillRect(cx-side, cy-side, side*2, side*2)

      root.drawUnitPaths(ctx, root.gridUnits, side, cx, cy, crx, srx, cry, sry, "rgba(235,224,248,0.20)", 0.8)
      root.drawUnitPaths(ctx, root.coastUnits, side, cx, cy, crx, srx, cry, sry, "rgba(245,239,249,0.92)", 1.15)
      root.drawUnitPaths(ctx, root.boundaryUnits, side, cx, cy, crx, srx, cry, sry, "rgba(211,188,239,0.56)", 0.8)

      // Draw all timezone clocks in this one canvas instead of 63 QML delegates.
      ctx.font = "bold 7px sans-serif"
      ctx.textAlign = "center"; ctx.textBaseline = "middle"
      for (var cityIndex = 0; cityIndex < root.cityUnits.length; ++cityIndex) {
        var city = root.cityUnits[cityIndex]
        var gx = cry*city.x + sry*city.z, rz = -sry*city.x + cry*city.z
        var gy = crx*city.y - srx*rz, depth = srx*city.y + crx*rz
        if (depth <= 0.10) continue
        var mx = cx + gx*side, my = cy - gy*side
        var label = root.timeFor(city.timezone)
        var boxWidth = Math.max(38, ctx.measureText(label).width + 8)
        ctx.fillStyle = "rgba(21,13,31,0.78)"
        ctx.fillRect(mx-boxWidth/2, my-7, boxWidth, 14)
        ctx.strokeStyle = "rgba(255,255,255,0.30)"; ctx.lineWidth = 0.7
        ctx.strokeRect(mx-boxWidth/2, my-7, boxWidth, 14)
        ctx.fillStyle = "#ffffff"
        ctx.fillText(label, mx, my+0.3)
      }
      ctx.restore()
      ctx.beginPath(); ctx.arc(cx, cy, side, 0, Math.PI*2)
      ctx.strokeStyle = "rgba(255,255,255,0.72)"; ctx.lineWidth = 1.2; ctx.stroke()
      var atmosphere = ctx.createRadialGradient(cx,cy,side*.94,cx,cy,side*1.05)
      atmosphere.addColorStop(0,"rgba(204,176,255,0.12)"); atmosphere.addColorStop(1,"rgba(204,176,255,0)")
      ctx.fillStyle=atmosphere; ctx.beginPath(); ctx.arc(cx,cy,side*1.05,0,Math.PI*2); ctx.fill()
    }
  }

  Column {
    anchors.horizontalCenter: parent.horizontalCenter; anchors.bottom: parent.bottom; spacing: 2
    Text { anchors.horizontalCenter: parent.horizontalCenter; text: root.countdownText; color: "white"; font.pixelSize: 14; font.bold: true; style: Text.Outline; styleColor: "#66331c43" }
    Text {
      anchors.horizontalCenter: parent.horizontalCenter
      text: "FUSO DE REFERÊNCIA · " + (root.selectedTimezone || root.timezone).replace("_", " ")
      color: "#e6dce9"; font.pixelSize: 8
    }
  }
  MouseArea {
    anchors.fill: parent; acceptedButtons: Qt.LeftButton
    property point prior: Qt.point(0,0)
    property bool moved: false
    onPressed: function(m) { root.dragging = true; moved = false; prior = Qt.point(m.x,m.y) }
    onPositionChanged: function(m) {
      if (!pressed) return
      if (Math.abs(m.x-prior.x) + Math.abs(m.y-prior.y) > 2) moved = true
      root.longitude += (m.x-prior.x)*0.45
      root.latitude = root.clamp(root.latitude+(m.y-prior.y)*0.35,-80,80)
      prior=Qt.point(m.x,m.y); globeCanvas.requestPaint()
    }
    onReleased: function(m) {
      root.dragging = false
      if (!moved) {
        var city = root.nearestCity(m.x, m.y)
        if (city) root.selectedTimezone = city.timezone
      }
    }
    onWheel: function(w) { root.zoom = root.clamp(root.zoom + (w.angleDelta.y > 0 ? 0.08 : -0.08),0.8,1.6); globeCanvas.requestPaint() }
    onDoubleClicked: { root.zoom = 1; globeCanvas.requestPaint() }
  }
  Row {
    anchors.right: parent.right; anchors.top: parent.top; anchors.margins: 8; spacing: 2
    ToolButton { text: "−"; onClicked: { root.zoom = root.clamp(root.zoom-0.1,0.8,1.6); globeCanvas.requestPaint() } }
    ToolButton { text: "+"; onClicked: { root.zoom = root.clamp(root.zoom+0.1,0.8,1.6); globeCanvas.requestPaint() } }
  }
  Timer {
    interval: 100; repeat: true; running: root.active && root.autoRotate && !root.dragging
    onTriggered: { root.longitude += root.rotationSpeed * interval / 1000; globeCanvas.requestPaint() }
  }
  onWidthChanged: globeCanvas.requestPaint()
  onHeightChanged: globeCanvas.requestPaint()
  onLongitudeChanged: globeCanvas.requestPaint()
  onLatitudeChanged: globeCanvas.requestPaint()
  onZoomChanged: globeCanvas.requestPaint()
  onLiveChanged: globeCanvas.requestPaint()
  onInitialZoomChanged: { zoom = initialZoom; globeCanvas.requestPaint() }
  onTimezoneChanged: selectedTimezone = timezone
  onActiveChanged: if (!active) { zoom = initialZoom; selectedTimezone = timezone; globeCanvas.requestPaint() }
}
