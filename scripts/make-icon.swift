#!/usr/bin/env swift
// Draws the original app icon: a sheet of lined paper on a blue squircle, with
// a two-way arrow for writing direction. Writes a 1024 px PNG.
//   swift scripts/make-icon.swift out.png
import AppKit

let size: CGFloat = 1024
let output = CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "icon_1024.png"
let image = NSImage(size: NSSize(width: size, height: size))
image.lockFocus()
guard let context = NSGraphicsContext.current?.cgContext else { fatalError("no context") }

// Background: macOS-style rounded square with the standard 100 px margin.
let tile = CGRect(x: 100, y: 100, width: 824, height: 824)
let tilePath = CGPath(roundedRect: tile, cornerWidth: 185, cornerHeight: 185, transform: nil)
context.saveGState()
context.setShadow(offset: CGSize(width: 0, height: -12), blur: 28, color: NSColor.black.withAlphaComponent(0.30).cgColor)
context.addPath(tilePath)
context.setFillColor(NSColor.black.cgColor)
context.fillPath()
context.restoreGState()
context.saveGState()
context.addPath(tilePath)
context.clip()
let background = CGGradient(
    colorsSpace: CGColorSpace(name: CGColorSpace.sRGB),
    colors: [
        NSColor(srgbRed: 0.27, green: 0.62, blue: 0.98, alpha: 1).cgColor,
        NSColor(srgbRed: 0.13, green: 0.36, blue: 0.84, alpha: 1).cgColor,
    ] as CFArray, locations: [0, 1])!
context.drawLinearGradient(background, start: CGPoint(x: 512, y: 924), end: CGPoint(x: 512, y: 100), options: [])
context.restoreGState()

// Paper sheet with a folded corner.
let sheet = CGRect(x: 262, y: 190, width: 500, height: 610)
let fold: CGFloat = 110
let paper = CGMutablePath()
paper.move(to: CGPoint(x: sheet.minX + 28, y: sheet.minY))
paper.addLine(to: CGPoint(x: sheet.maxX - 28, y: sheet.minY))
paper.addQuadCurve(to: CGPoint(x: sheet.maxX, y: sheet.minY + 28), control: CGPoint(x: sheet.maxX, y: sheet.minY))
paper.addLine(to: CGPoint(x: sheet.maxX, y: sheet.maxY - fold))
paper.addLine(to: CGPoint(x: sheet.maxX - fold, y: sheet.maxY))
paper.addLine(to: CGPoint(x: sheet.minX + 28, y: sheet.maxY))
paper.addQuadCurve(to: CGPoint(x: sheet.minX, y: sheet.maxY - 28), control: CGPoint(x: sheet.minX, y: sheet.maxY))
paper.addLine(to: CGPoint(x: sheet.minX, y: sheet.minY + 28))
paper.addQuadCurve(to: CGPoint(x: sheet.minX + 28, y: sheet.minY), control: CGPoint(x: sheet.minX, y: sheet.minY))
paper.closeSubpath()
context.saveGState()
context.setShadow(offset: CGSize(width: 0, height: -10), blur: 24, color: NSColor.black.withAlphaComponent(0.25).cgColor)
context.addPath(paper)
context.setFillColor(NSColor(srgbRed: 0.99, green: 0.99, blue: 0.97, alpha: 1).cgColor)
context.fillPath()
context.restoreGState()

let corner = CGMutablePath()
corner.move(to: CGPoint(x: sheet.maxX, y: sheet.maxY - fold))
corner.addLine(to: CGPoint(x: sheet.maxX - fold + 14, y: sheet.maxY - fold))
corner.addQuadCurve(to: CGPoint(x: sheet.maxX - fold, y: sheet.maxY - fold + 14), control: CGPoint(x: sheet.maxX - fold, y: sheet.maxY - fold))
corner.addLine(to: CGPoint(x: sheet.maxX - fold, y: sheet.maxY))
corner.closeSubpath()
context.addPath(corner)
context.setFillColor(NSColor(srgbRed: 0.84, green: 0.88, blue: 0.94, alpha: 1).cgColor)
context.fillPath()

// Text lines: the upper ones flush left, the lower ones flush right.
context.setLineCap(.round)
context.setLineWidth(26)
context.setStrokeColor(NSColor(srgbRed: 0.66, green: 0.72, blue: 0.80, alpha: 1).cgColor)
let left = sheet.minX + 70, right = sheet.maxX - 70
for (y, length) in [(690.0, 250.0), (620.0, 330.0)] {
    context.move(to: CGPoint(x: left, y: y)); context.addLine(to: CGPoint(x: left + length, y: y))
}
for (y, length) in [(330.0, 330.0), (260.0, 230.0)] {
    context.move(to: CGPoint(x: right, y: y)); context.addLine(to: CGPoint(x: right - length, y: y))
}
context.strokePath()

// Two-way arrow across the middle of the sheet.
let accent = NSColor(srgbRed: 0.13, green: 0.36, blue: 0.84, alpha: 1).cgColor
context.setStrokeColor(accent)
context.setFillColor(accent)
context.setLineWidth(34)
let midY: CGFloat = 475, x0 = sheet.minX + 95, x1 = sheet.maxX - 95, head: CGFloat = 62
context.move(to: CGPoint(x: x0 + head * 0.6, y: midY)); context.addLine(to: CGPoint(x: x1 - head * 0.6, y: midY))
context.strokePath()
for (tip, direction) in [(x0, 1.0), (x1, -1.0)] {
    let arrow = CGMutablePath()
    arrow.move(to: CGPoint(x: tip, y: midY))
    arrow.addLine(to: CGPoint(x: tip + direction * head * 1.25, y: midY + head))
    arrow.addLine(to: CGPoint(x: tip + direction * head * 1.25, y: midY - head))
    arrow.closeSubpath()
    context.addPath(arrow)
    context.setLineJoin(.round)
    context.setLineWidth(14)
    context.drawPath(using: .fillStroke)
}

image.unlockFocus()
let bitmap = NSBitmapImageRep(
    bitmapDataPlanes: nil, pixelsWide: Int(size), pixelsHigh: Int(size), bitsPerSample: 8, samplesPerPixel: 4,
    hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
bitmap.size = image.size
NSGraphicsContext.saveGraphicsState()
NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: bitmap)
image.draw(in: NSRect(x: 0, y: 0, width: size, height: size))
NSGraphicsContext.restoreGraphicsState()
try! bitmap.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: output))
print(output)
