import AppKit

/// Barry in `mood`, posed as `pose`, as a template image: a single colour
/// that macOS turns black or white with the menu bar, with his eyes and mouth
/// cut out. What sits beside him (a cup, a bowl, the mess) makes the image
/// wider. Coordinates are in points with y down, as in the design.
func barry(_ mood: Mood, pose: Pose, mess: Bool, peeking: Bool) -> NSImage {
    var look = Look(mood)
    if peeking, peeks(mood) {
        look.eyes = .open
    }
    let badge = look.badge ?? (mess ? .pile : nil)
    let size = NSSize(width: badge != nil ? 42 : look.sweat ? 32 : 30, height: 22)
    let image = NSImage(size: size, flipped: true) { _ in
        NSColor.black.set()
        // Standing, his feet reach the ground; sitting, the pill does, and
        // getting up lifts the pill off the feet behind it.
        let ground = 18.5
        let feetTop = ground - 16.4 + pose.hop
        if pose.stand > 0.01 {
            for x in [8.5, 18.1] {
                NSBezierPath(roundedRect: NSRect(x: x, y: feetTop + 13, width: 3.4, height: 3.4), xRadius: 1.2, yRadius: 1.2).fill()
            }
        }
        let body = NSPoint(x: 2, y: ground - 14 - 2.4 * pose.stand + pose.hop)
        drawBody(look, at: body)
        let face = faceShift(look, pose: pose)
        drawEyes(look, pose: pose, shift: face.eyes, at: body)
        drawMouth(look.mouth, outline: look.outline, at: NSPoint(x: body.x + face.mouth.dx, y: body.y + face.mouth.dy))
        if let badge {
            drawBadge(badge, groundOffset: ground - 18)
        }
        return true
    }
    image.isTemplate = true
    image.accessibilityDescription = "Barry, \(mood.rawValue)"
    return image
}

/// Whether `mood`'s eyes are shut or happy arcs, which open only to peek at
/// the pointer now and then. Being petted, he keeps them happy.
func peeks(_ mood: Mood) -> Bool {
    guard mood != .petted else { return false }
    let eyes = Look(mood).eyes
    return eyes == .happy || eyes == .closed
}

private enum Eyes {
    case open, happy, closed, half, tired, squeeze, wide, dots, ring
}

private enum Mouth {
    case none, small, yawn, wavy
}

private enum Badge {
    case cup, bowl, ellipsis, pile, zz, ball, crumbs
}

/// How a mood looks: eyes, mouth, body, and what sits beside him.
private struct Look {
    var eyes = Eyes.open
    var mouth = Mouth.none
    /// An outlined body instead of a solid one, for sick and drained.
    var outline = false
    var track = false
    var sweat = false
    /// Where the eyes look on their own, in points, on top of the pointer.
    var offset = CGVector.zero
    var badge: Badge?

    init(_ mood: Mood) {
        switch mood {
        case .content: break
        case .happy: eyes = .happy
        case .coffee: badge = .cup; offset = CGVector(dx: 0.8, dy: 0)
        case .hungry: mouth = .small; badge = .bowl; offset = CGVector(dx: 0.8, dy: -0.4)
        case .bored: eyes = .half; badge = .ellipsis; offset = CGVector(dx: 0.6, dy: 0)
        case .tired: eyes = .tired
        case .yawning: eyes = .squeeze; mouth = .yawn; offset = CGVector(dx: 0, dy: -0.8)
        case .dirty: eyes = .half; badge = .pile; offset = CGVector(dx: 0.8, dy: 0.3)
        case .sick: eyes = .dots; mouth = .wavy; outline = true; offset = CGVector(dx: 0, dy: -0.4)
        case .asleep: eyes = .closed; badge = .zz
        case .dozing: eyes = .closed
        case .drained: eyes = .ring; outline = true; track = true; offset = CGVector(dx: 0, dy: 0.6)
        case .busy: eyes = .wide; sweat = true
        case .playing: eyes = .happy; badge = .ball
        case .eating: eyes = .happy; mouth = .small; badge = .crumbs; offset = CGVector(dx: 0, dy: -0.6)
        case .petted: eyes = .happy
        }
    }
}

private func drawBody(_ look: Look, at body: NSPoint) {
    let pill = NSRect(x: body.x, y: body.y, width: 26, height: 14)
    if look.outline {
        let outline = NSBezierPath(roundedRect: pill.insetBy(dx: 0.5, dy: 0.5), xRadius: 6.5, yRadius: 6.5)
        outline.lineWidth = 1
        outline.stroke()
    } else {
        NSBezierPath(roundedRect: pill, xRadius: 7, yRadius: 7).fill()
    }
    if look.track {
        // A low battery: a little left of a fill, as on the timer's bar, with
        // a straight edge where it ends.
        NSBezierPath(roundedRect: NSRect(x: body.x + 3, y: body.y + 3, width: 8, height: 8), xRadius: 4, yRadius: 4).fill()
        NSRect(x: body.x + 7, y: body.y + 3, width: 3, height: 8).fill()
    }
    if look.sweat {
        let drop = NSBezierPath()
        drop.move(to: NSPoint(x: body.x + 27.5, y: body.y + 0.3))
        drop.curve(to: NSPoint(x: body.x + 27.5, y: body.y + 3.9), controlPoint: NSPoint(x: body.x + 25.8, y: body.y + 2.9))
        drop.curve(to: NSPoint(x: body.x + 27.5, y: body.y + 0.3), controlPoint: NSPoint(x: body.x + 29.2, y: body.y + 2.9))
        drop.fill()
    }
}

/// How far the eyes and the mouth move from where they rest: the eyes by the
/// mood's own look plus the pointer's, the mouth by the pointer's part only,
/// so the face looks around as one.
private func faceShift(_ look: Look, pose: Pose) -> (eyes: CGVector, mouth: CGVector) {
    guard look.eyes != .closed, look.eyes != .squeeze else { return (look.offset, .zero) }
    // The eyes look as far as the pill leaves them room, each staying a point
    // inside its edge.
    let radius = look.eyes == .wide ? 2.7 : look.eyes == .ring ? 2.75 : 2.15
    let reach = 7 - radius - 1
    // Sideways they also have the 2 points from where they rest to where the
    // pill's round ends begin.
    var eyes = inPill(CGVector(
        dx: look.offset.dx + (pose.x - 0.5) * 2 * (2 + reach),
        dy: look.offset.dy + pose.y * reach
    ), reach: reach)
    // A mouth, below the eyes, stays a point above the pill's bottom edge.
    let mouthBottom: Double? = switch look.mouth {
    case .none: nil
    case .small: 11.7
    case .yawn: 12
    case .wavy: 11.6
    }
    if let mouthBottom {
        eyes.dy = min(eyes.dy, look.offset.dy + 13 - mouthBottom)
    }
    return (eyes, CGVector(dx: eyes.dx - look.offset.dx, dy: eyes.dy - look.offset.dy))
}

/// Draws the eyes, moved by `shift`. On a solid body they are cut out of it;
/// on an outlined one they are drawn. Open eyes close with the pose's lid.
private func drawEyes(_ look: Look, pose: Pose, shift: CGVector, at body: NSPoint) {
    let follows = look.eyes != .closed && look.eyes != .squeeze
    let dx = shift.dx
    let dy = shift.dy
    // A blink flattens the eye toward a slit.
    let squash = follows ? max(0.12, 1 - pose.lid) : 1
    for (index, x) in [9.0, 17.0].enumerated() {
        var transform = AffineTransform(translationByX: body.x + x + dx, byY: body.y + 7 + dy)
        transform.scale(x: 1, y: squash)
        let mirror = index == 1 ? -1.0 : 1.0
        func shape(_ path: NSBezierPath) -> NSBezierPath {
            path.transform(using: transform)
            return path
        }
        switch look.eyes {
        case .open:
            cut { shape(NSBezierPath(ovalIn: circle(2.15))).fill() }
        case .happy:
            stroke(shape(arc(from: NSPoint(x: -2.1, y: 0.9), to: NSPoint(x: 2.1, y: 0.9), control: NSPoint(x: 0, y: -2.6))), width: 1.5, cut: !look.outline)
        case .closed:
            stroke(shape(arc(from: NSPoint(x: -2.2, y: -0.8), to: NSPoint(x: 2.2, y: -0.8), control: NSPoint(x: 0, y: 2.6))), width: 1.5, cut: !look.outline)
        case .half:
            cut { shape(halfOval(width: 2.15, height: 2.15, top: 0)).fill() }
        case .tired:
            cut { shape(halfOval(width: 1.9, height: 1.1, top: 0.6)).fill() }
        case .squeeze:
            let path = NSBezierPath()
            path.move(to: NSPoint(x: -1.4 * mirror, y: -1.5))
            path.line(to: NSPoint(x: 1.4 * mirror, y: 0))
            path.line(to: NSPoint(x: -1.4 * mirror, y: 1.5))
            path.lineJoinStyle = .round
            stroke(shape(path), width: 1.4, cut: true)
        case .wide:
            cut { shape(NSBezierPath(ovalIn: circle(2.7))).fill() }
            shape(NSBezierPath(ovalIn: circle(0.95))).fill()
        case .dots:
            shape(NSBezierPath(ovalIn: circle(1.1).offsetBy(dx: 0, dy: -0.4))).fill()
        case .ring:
            stroke(shape(NSBezierPath(ovalIn: circle(2.3))), width: 0.9, cut: false)
            cut { shape(NSBezierPath(ovalIn: circle(1.85))).fill() }
        }
    }
}

/// `shift` for the pair of eyes, shortened where it would take an eye's
/// centre further than `reach` from the pill's centre line, which runs
/// between the middles of its round ends. The eye the pair moves toward
/// meets the edge first.
private func inPill(_ shift: CGVector, reach: Double) -> CGVector {
    let rest = shift.dx < 0 ? 9.0 : 17.0
    let eye = rest + shift.dx
    let nearest = min(max(eye, 7), 19)
    let out = CGVector(dx: eye - nearest, dy: shift.dy)
    let distance = (out.dx * out.dx + out.dy * out.dy).squareRoot()
    guard distance > reach else { return shift }
    let scale = reach / distance
    return CGVector(dx: nearest + out.dx * scale - rest, dy: out.dy * scale)
}

private func drawMouth(_ mouth: Mouth, outline: Bool, at body: NSPoint) {
    switch mouth {
    case .none:
        break
    case .small:
        cut { NSBezierPath(ovalIn: NSRect(x: body.x + 11.7, y: body.y + 9.5, width: 2.6, height: 2.2)).fill() }
    case .yawn:
        cut { NSBezierPath(ovalIn: NSRect(x: body.x + 11.3, y: body.y + 8.4, width: 3.4, height: 3.6)).fill() }
    case .wavy:
        let wave = NSBezierPath()
        var x = body.x + 9.6
        let y = body.y + 10.6
        wave.move(to: NSPoint(x: x, y: y))
        for bump in [-1.0, 1.0, -1.0] {
            wave.curve(to: NSPoint(x: x + 2.27, y: y), controlPoint: NSPoint(x: x + 1.13, y: y + bump))
            x += 2.27
        }
        stroke(wave, width: 1, cut: !outline)
    }
}

private func drawBadge(_ badge: Badge, groundOffset: Double) {
    let shift = AffineTransform(translationByX: 0, byY: groundOffset)
    func at(_ path: NSBezierPath) -> NSBezierPath {
        path.transform(using: shift)
        return path
    }
    func dot(_ x: Double, _ y: Double, _ r: Double) {
        at(NSBezierPath(ovalIn: NSRect(x: x - r, y: y - r, width: 2 * r, height: 2 * r))).fill()
    }
    func wisps(_ xs: [Double], from y: Double) {
        let path = NSBezierPath()
        for x in xs {
            path.move(to: NSPoint(x: x, y: y))
            path.curve(to: NSPoint(x: x, y: y - 2.2), controlPoint: NSPoint(x: x - 0.8, y: y - 1.1))
        }
        stroke(at(path), width: 0.9, cut: false)
    }
    switch badge {
    case .cup:
        at(NSBezierPath(roundedRect: NSRect(x: 32, y: 12, width: 5, height: 5), xRadius: 1.5, yRadius: 1.5)).fill()
        at(NSBezierPath(rect: NSRect(x: 32, y: 12, width: 5, height: 2))).fill()
        let handle = NSBezierPath()
        handle.appendArc(withCenter: NSPoint(x: 37, y: 14.5), radius: 1.5, startAngle: -90, endAngle: 90, clockwise: false)
        stroke(at(handle), width: 1, cut: false)
        wisps([33.6, 35.4], from: 10.5)
    case .bowl:
        let bowl = halfOval(width: 4, height: 3.5, top: 0)
        bowl.transform(using: AffineTransform(translationByX: 35.5, byY: 14))
        at(bowl).fill()
    case .ellipsis:
        for x in [32.0, 35, 38] {
            dot(x, 16, 0.9)
        }
    case .pile:
        for (y, rx, ry) in [(16.6, 4.0, 1.4), (14.6, 2.8, 1.2), (12.8, 1.6, 1.0)] {
            at(NSBezierPath(ovalIn: NSRect(x: 35.5 - rx, y: y - ry, width: 2 * rx, height: 2 * ry))).fill()
        }
        wisps([33, 38], from: 10.4)
    case .zz:
        let zz = NSBezierPath()
        for (x, y, w, h) in [(31.0, 11.5, 2.6, 3.0), (35, 6, 3.6, 4)] {
            zz.move(to: NSPoint(x: x, y: y))
            zz.line(to: NSPoint(x: x + w, y: y))
            zz.line(to: NSPoint(x: x, y: y + h))
            zz.line(to: NSPoint(x: x + w, y: y + h))
        }
        zz.lineJoinStyle = .round
        stroke(at(zz), width: 1.1, cut: false)
    case .ball:
        dot(35.5, 15, 3)
        let seam = NSBezierPath()
        seam.move(to: NSPoint(x: 32.8, y: 13.6))
        seam.curve(to: NSPoint(x: 38.2, y: 13.6), controlPoint: NSPoint(x: 35.5, y: 15.2))
        stroke(at(seam), width: 0.8, cut: true)
    case .crumbs:
        for (x, y) in [(31.5, 15.0), (33, 17), (34.6, 15.8)] {
            dot(x, y, 0.6)
        }
    }
}

private func circle(_ r: Double) -> NSRect {
    NSRect(x: -r, y: -r, width: 2 * r, height: 2 * r)
}

private func arc(from start: NSPoint, to end: NSPoint, control: NSPoint) -> NSBezierPath {
    let path = NSBezierPath()
    path.move(to: start)
    path.curve(to: end, controlPoint: control)
    return path
}

/// The lower half of an oval `width` and `height` from its middle, with its
/// flat side at `top`.
private func halfOval(width: Double, height: Double, top: Double) -> NSBezierPath {
    let path = NSBezierPath()
    path.move(to: NSPoint(x: 1, y: 0))
    path.appendArc(withCenter: .zero, radius: 1, startAngle: 0, endAngle: 180, clockwise: false)
    path.close()
    path.transform(using: AffineTransform(scaleByX: width, byY: height))
    path.transform(using: AffineTransform(translationByX: 0, byY: top))
    return path
}

private func stroke(_ path: NSBezierPath, width: Double, cut cutting: Bool) {
    path.lineWidth = width
    path.lineCapStyle = .round
    if cutting {
        cut { path.stroke() }
    } else {
        path.stroke()
    }
}

/// Runs `draw` as a cut: whatever it paints becomes a hole in the image.
private func cut(_ draw: () -> Void) {
    let context = NSGraphicsContext.current
    context?.compositingOperation = .clear
    draw()
    context?.compositingOperation = .sourceOver
}
