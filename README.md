# BiteSafe

BiteSafe is an offline iPhone prototype that scans printed menus and food labels for potential allergens based on your allergy profile.

**[Try the interactive demo in your browser ↗](https://raw.githack.com/shriyakapila/BiteSafe/f5b79e75f7b94821677e7741259aec3a492f3935/Preview/index.html)**

Open **Filters → Custom terms**, enter `MSG, kiwi, mustard`, then tap **Done** and paste `Kiwi salad with mustard dressing`. The demo flags kiwi and mustard. The browser demo uses a simulated camera and scripted results. The iPhone app runs text recognition and allergen detection on-device.

## How it works

BiteSafe reads photos on-device with Apple Vision. For restaurant menus, it also runs Tesseract to recover words the first reader may have missed. It matches recognized ingredient terms against the user’s selected allergens and uses local classification models to flag possible ingredients for verification.

Users can correct the extracted text or take a guided close-up of the same dish. On a retake, BiteSafe keeps earlier warnings visible alongside any new findings.

If you have a food allergy, confirm ingredients with restaurant staff before ordering.

## Results

**Menu scanning.** BiteSafe achieved **78.4% precision and 35.2% recall** on 70 dish scans from five held-out restaurant chains without access to a restaurant allergen guide. It detected 11 more allergen occurrences than the earlier scanner, with the same 16 confirmed false alerts.

**Guided retakes.** In a separate test, second photos recovered **4 of 19 missed allergens** across 15 dishes where BiteSafe requested a retake. They added **zero confirmed false alerts** in that group.

## How I tested BiteSafe

<details>
<summary><strong>Menu scanning without a restaurant guide</strong></summary>

I tested 70 manually framed dish images from seven real menu photographs. All nine major US allergens were represented. I selected all nine filters, ran the app’s recognition code on an Apple Silicon Mac, and compared each dish’s warnings with restaurant references.

- **Precision.** Of 74 alerts I could check against a reference, 58 were correct and 16 were false. I excluded three additional alerts from the precision calculation because the references were inconclusive.
- **Recall.** BiteSafe detected 58 of 165 known dish/allergen pairs and missed 107. The earlier scanner detected 47 on the same images.
- **Quiet scans.** Three scans produced no warning, ingredient question, or retake request. Each missed at least one known allergen.

Several dishes shared a photograph. The recipes in published references may also differ from those served when the menus were photographed.

</details>

<details>
<summary><strong>Guided retakes</strong></summary>

I compared two photographed views of each of 18 dishes from four chains. The app kept the first scan’s warnings. I counted how many previously missed allergens the second view recovered and whether it introduced any false alerts.

- **When BiteSafe requested a retake (15 dishes).** The second view recovered 4 of 19 initially missed allergens and added zero confirmed false alerts. Seven dishes still triggered a retake request after the second photo.
- **Across all 18 dishes.** The second view recovered 7 of 28 initially missed allergens and added one false wheat alert. Recall rose from 12.5% on the first view to 34.4% across both views.

Thirteen pairs were smoothies. All seven recoveries came from savory dishes. The photos were taken independently of the app, so this test measured what a second view could recover. I haven’t measured how often the framing guide helps someone take a clearer photo on an iPhone.

</details>

## Run locally

Open `BiteSafe.xcodeproj` in Xcode and select the **BiteSafe** scheme. Run it on an iPhone with iOS 17 or later, or use an iPhone simulator on an Apple Silicon Mac. To try the live camera, select your development team under **Signing & Capabilities** and run on a physical iPhone. No API keys are required.
