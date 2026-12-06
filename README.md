# BiteSafe

BiteSafe is an offline iPhone prototype for reviewing a printed menu or ingredient label against a personal allergy profile. Scan with the camera, choose a photo, or paste text. Review the extracted wording, inspect warnings, and record ingredient answers from the kitchen. A quiet scan cannot establish that a dish is safe to eat.

![BiteSafe restaurant menu scan screen](Preview/screen.png)

**Try the interactive preview.**  [Try the interactive BiteSafe demo in your browser ↗](https://raw.githack.com/shriyakapila/BiteSafe/f359f78b2b80302a0368df4b35524f0336425c05/Preview/index.html) locally in a browser. Switch scan modes, change filters, and try the simulated camera and guided retake. The preview uses fictional examples and scripted results. The iPhone app runs the actual recognition models.

## No-guide menu performance

**78.4% precision and 35.2% recall** on 70 manually framed dish scans from seven real menu photographs across five held-out restaurant chains. All nine major US allergens were represented. The scanner received the image and selected filters. Restaurant references were used for scoring.

- Of 74 alerts with a known reference label, 58 were correct and 16 were false. Three additional alerts had insufficient reference information and were excluded from precision.
- Of 165 known dish/allergen pairs, the scanner detected 58 and missed 107. The earlier scanner found 47 on the same images, with the same 16 confirmed false alerts.
- The scanner requested 48 retakes and 24 ingredient verifications. All three scans with no warning, retake, or verification request missed a known allergen.

These figures measure individual dish/allergen pairs. Recognition ran locally on an Apple Silicon Mac using the app’s scanning code. Multiple dishes came from the same photograph, and historical menus can differ from the recipes described in published guides.

## Guided retake evaluation

A separate test paired two photographed views for each of 18 dishes at four chains. The app keeps first-scan warnings visible when a user retakes the same dish.

- **When the scanner requested a retake** (15 dishes), the second view recovered **4 of 19** initially missed allergens and added **zero confirmed false alerts**. Seven still triggered a retake.
- **Across all 18 pairs**, the second view recovered **7 of 28** initially missed allergens and added **one false wheat alert**. Recall rose from 4/32 (12.5%) to 11/32 (34.4%).

Thirteen pairs were smoothies. All seven recoveries were on savory dishes. The photos were taken independently of the app, so this test measures the value of another view. The effect of the framing guide on live iPhone users remains unmeasured.

## Run the app

Open `BiteSafe.xcodeproj` in Xcode, select the BiteSafe scheme, and run on an iPhone with iOS 17 or later or an Apple Silicon iPhone simulator. For a physical device, select your development team under Signing & Capabilities. Use a physical iPhone for the live camera. No API keys are required.

Apple Vision reads labels and menus. A bundled English Tesseract reader supplies an additional reading for menu photos. Ingredient matching and local models check selected allergens and custom terms. The release runs in no-guide mode. The evaluation photographs and restaurant charts remain private.

## Check the analyzer

```sh
xcrun swiftc BiteSafe/Analyzer.swift Checks/main.swift -o /tmp/bitesafe-check
/tmp/bitesafe-check
```

See [native dependencies and rebuild instructions](Native/README.md) for the bundled OCR library and upstream licenses.
