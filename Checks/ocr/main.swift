import Foundation
import CoreGraphics
import ImageIO
precondition(LabelReader.readability("Grilled chicken with rice") == 1)
precondition(LabelReader.readability("  7.99  ") == 0)
precondition(LabelReader.readability("CHI(XEN S￿IID B£ST") < 0.71)
precondition(LabelReader.readability("JR. BACON CHEESEBURGER™ (10pc)") == 1)
let context = CGContext(data: nil, width: 120, height: 80, bitsPerComponent: 8, bytesPerRow: 0,
                        space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.none.rawValue)!
context.setFillColor(gray: 1, alpha: 1)
context.fill(CGRect(x: 0,y: 0,width: 120,height: 80))
let data = NSMutableData()
let dest = CGImageDestinationCreateWithData(data, "public.png" as CFString, 1, nil)!
CGImageDestinationAddImage(dest, context.makeImage()!, nil)
precondition(CGImageDestinationFinalize(dest))
let scan = try LabelReader.scan(data as Data)
precondition(scan.needsRetake)
print("Photo readability and blank-photo retake checks passed.")
