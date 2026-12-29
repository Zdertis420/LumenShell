import QtQuick
import QtTest
import "../../modules/notifications" as Notifications

TestCase {
    id: testCase

    name: "NotificationExpiryIndicator"

    Component {
        id: indicatorComponent

        Notifications.ExpiryIndicator {
            mode: "line"
            timeoutMs: 5000
            remainingMs: 5000
            settings: ({})
            style: ({ spacing: { xl: 24 }, border: { thin: 1 }, radius: { sm: 4 }, font: { caption: 11 } })
            fontLook: ({ family: "sans-serif", weight: Font.Normal, italic: false })
            foreground: "black"
            trackColor: "white"
        }
    }

    function test_fractionAndRoundedSeconds() {
        const indicator = createTemporaryObject(indicatorComponent, testCase);
        compare(indicator.fraction, 1);
        compare(indicator.countdown, "5s");
        indicator.remainingMs = 2501;
        fuzzyCompare(indicator.fraction, 0.5002, 0.0001);
        compare(indicator.countdown, "3s");
        indicator.remainingMs = 0;
        compare(indicator.fraction, 0);
        compare(indicator.countdown, "0s");
        indicator.remainingMs = 6000;
        compare(indicator.fraction, 1);
        indicator.timeoutMs = 0;
        compare(indicator.fraction, 0);
    }

    function test_modesUseConfiguredDimensions() {
        const indicator = createTemporaryObject(indicatorComponent, testCase);
        compare(indicator.implicitHeight, 2);
        indicator.settings = ({ timerThickness: 6, timerSize: 32, timerTextSize: 14 });
        compare(indicator.implicitHeight, 6);
        indicator.mode = "circle";
        compare(indicator.implicitWidth, 32);
        compare(indicator.implicitHeight, 32);
        indicator.mode = "text";
        verify(indicator.implicitWidth > 0);
        verify(indicator.implicitHeight > 0);
    }
}
