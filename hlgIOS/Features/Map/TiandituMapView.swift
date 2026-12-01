import CoreLocation
import SwiftUI
import WebKit

enum MapConfig {
    /// 天地图浏览器端 Key。该 Key 只能由 WKWebView 中的天地图 JavaScript API 使用。
    static let tiandituKey = "34ae3e7ee4213a94577dc31aae8da94f"
    static let tiandituReferer = "https://www.tianditu.gov.cn/"
}

/// Tianditu's official attribution mark. The image also contains the
/// "天地图 MAP WORLD" wordmark so screenshots clearly identify the map source.
struct TiandituAttribution: View {
    var body: some View {
        HStack(spacing: 6) {
            Text("地图服务由")
                .font(.system(size: 10.5))
                .foregroundStyle(Theme.ink3)

            Image("TiandituLogo")
                .resizable()
                .scaledToFit()
                .frame(width: 92, height: 42)

            Spacer(minLength: 0)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("地图服务由天地图提供")
    }
}

struct TiandituMapView: UIViewRepresentable {
    var center: CLLocationCoordinate2D
    var span: Double = 0.02
    var interactive: Bool = true
    /// 改动这个值会把地图重新定位到 center
    var recenterToken: Int = 0
    var onCenterChanged: ((CLLocationCoordinate2D) -> Void)?

    func makeCoordinator() -> Coordinator {
        Coordinator(center: center, span: span, interactive: interactive)
    }

    func makeUIView(context: Context) -> WKWebView {
        let userContentController = WKUserContentController()
        userContentController.add(context.coordinator, name: Coordinator.messageName)

        let configuration = WKWebViewConfiguration()
        configuration.userContentController = userContentController
        configuration.defaultWebpagePreferences.allowsContentJavaScript = true

        let webView = WKWebView(frame: .zero, configuration: configuration)
        webView.navigationDelegate = context.coordinator
        webView.isOpaque = false
        webView.backgroundColor = .clear
        webView.scrollView.backgroundColor = .clear
        webView.scrollView.isScrollEnabled = false
        webView.scrollView.bounces = false
        webView.scrollView.contentInsetAdjustmentBehavior = .never
        webView.allowsBackForwardNavigationGestures = false

        context.coordinator.webView = webView
        context.coordinator.onCenterChanged = onCenterChanged
        context.coordinator.recenterToken = recenterToken
        context.coordinator.loadMap()
        return webView
    }

    func updateUIView(_ webView: WKWebView, context: Context) {
        context.coordinator.onCenterChanged = onCenterChanged
        guard context.coordinator.recenterToken != recenterToken else { return }
        context.coordinator.recenterToken = recenterToken
        context.coordinator.moveMap(to: center, span: span)
    }

    static func dismantleUIView(_ webView: WKWebView, coordinator: Coordinator) {
        webView.stopLoading()
        webView.navigationDelegate = nil
        webView.configuration.userContentController.removeScriptMessageHandler(
            forName: Coordinator.messageName
        )
    }

    final class Coordinator: NSObject, WKNavigationDelegate, WKScriptMessageHandler {
        static let messageName = "tiandituMap"

        weak var webView: WKWebView?
        var onCenterChanged: ((CLLocationCoordinate2D) -> Void)?
        var recenterToken = 0

        private let initialCenter: CLLocationCoordinate2D
        private let initialSpan: Double
        private let interactive: Bool
        private var isMapReady = false
        private var pendingCenter: (CLLocationCoordinate2D, Double)?

        init(center: CLLocationCoordinate2D, span: Double, interactive: Bool) {
            self.initialCenter = center
            self.initialSpan = span
            self.interactive = interactive
        }

        func loadMap() {
            guard let webView else { return }
            isMapReady = false
            let html = Self.mapHTML(
                key: MapConfig.tiandituKey,
                center: initialCenter,
                zoom: Self.zoomLevel(for: initialSpan),
                interactive: interactive
            )
            webView.loadHTMLString(
                html,
                baseURL: URL(string: MapConfig.tiandituReferer)
            )
        }

        func moveMap(to coordinate: CLLocationCoordinate2D, span: Double) {
            guard let webView else { return }
            guard isMapReady else {
                pendingCenter = (coordinate, span)
                return
            }
            let js = """
            window.setMapCenter?.(
              \(coordinate.latitude),
              \(coordinate.longitude),
              \(Self.zoomLevel(for: span))
            );
            """
            webView.evaluateJavaScript(js)
        }

        func userContentController(
            _ userContentController: WKUserContentController,
            didReceive message: WKScriptMessage
        ) {
            guard message.name == Self.messageName,
                  let body = message.body as? [String: Any],
                  let type = body["type"] as? String else {
                return
            }

            if type == "ready" {
                DispatchQueue.main.async { [weak self] in
                    guard let self else { return }
                    self.isMapReady = true
                    if let pendingCenter = self.pendingCenter {
                        self.pendingCenter = nil
                        self.moveMap(to: pendingCenter.0, span: pendingCenter.1)
                    }
                }
                return
            }

            guard type == "center",
                  let latitude = (body["latitude"] as? NSNumber)?.doubleValue,
                  let longitude = (body["longitude"] as? NSNumber)?.doubleValue else {
                return
            }

            let coordinate = CLLocationCoordinate2D(
                latitude: latitude,
                longitude: longitude
            )
            DispatchQueue.main.async { [weak self] in
                self?.onCenterChanged?(coordinate)
            }
        }

        private static func zoomLevel(for span: Double) -> Int {
            let safeSpan = max(span, 0.0001)
            let level = Int((log2(360 / safeSpan) - 1).rounded())
            return min(max(level, 3), 18)
        }

        private static func mapHTML(
            key: String,
            center: CLLocationCoordinate2D,
            zoom: Int,
            interactive: Bool
        ) -> String {
            let interactiveScript = interactive
                ? """
                  map.enableDrag();
                  map.enableScrollWheelZoom(true);
                  map.enableDoubleClickZoom();
                  """
                : """
                  map.disableDrag();
                  map.disableScrollWheelZoom();
                  map.disableDoubleClickZoom();
                  """

            return """
            <!doctype html>
            <html lang="zh-CN">
            <head>
              <meta charset="utf-8">
              <meta name="viewport" content="width=device-width,initial-scale=1,maximum-scale=1,user-scalable=no">
              <style>
                html, body, #map {
                  width: 100%;
                  height: 100%;
                  margin: 0;
                  padding: 0;
                  overflow: hidden;
                  background: #f4f4f4;
                }
                .tdt-control-container { display: none !important; }
                #map-status {
                  position: fixed;
                  inset: 0;
                  display: flex;
                  align-items: center;
                  justify-content: center;
                  color: #777;
                  font: 13px -apple-system, BlinkMacSystemFont, "PingFang SC", sans-serif;
                  pointer-events: none;
                  z-index: 1000;
                }
                #center-pin {
                  position: fixed;
                  left: 50%;
                  top: 50%;
                  width: 38px;
                  height: 46px;
                  transform: translate(-50%, -100%);
                  z-index: 900;
                  pointer-events: none;
                  filter: drop-shadow(0 3px 4px rgba(0, 0, 0, 0.28));
                }
              </style>
              <script src="https://api.tianditu.gov.cn/api?v=4.0&amp;tk=\(key)"></script>
            </head>
            <body>
              <div id="map"></div>
              <svg id="center-pin" viewBox="0 0 38 46" aria-hidden="true">
                <path d="M19 45C16 39 4 29 4 17a15 15 0 1 1 30 0c0 12-12 22-15 28Z"
                      fill="#C2410C" stroke="#ffffff" stroke-width="2"/>
                <circle cx="19" cy="17" r="5" fill="#ffffff"/>
              </svg>
              <div id="map-status">天地图加载中…</div>
              <script>
                (function () {
                  function postCenter(latitude, longitude) {
                    try {
                      window.webkit.messageHandlers.\(Self.messageName).postMessage({
                        type: "center",
                        latitude: latitude,
                        longitude: longitude
                      });
                    } catch (error) {}
                  }

                  function postReady() {
                    try {
                      window.webkit.messageHandlers.\(Self.messageName).postMessage({
                        type: "ready"
                      });
                    } catch (error) {}
                  }

                  function initMap() {
                    if (typeof T === "undefined") {
                      document.getElementById("map-status").textContent = "天地图加载失败";
                      return;
                    }

                    var map = new T.Map("map");
                    window.tiandituMap = map;
                    document.getElementById("map-status").remove();
                    map.centerAndZoom(
                      new T.LngLat(\(center.longitude), \(center.latitude)),
                      \(zoom)
                    );
                    \(interactiveScript)

                    var reportCenter = function () {
                      var current = map.getCenter();
                      postCenter(current.lat, current.lng);
                    };

                    map.addEventListener("click", function (event) {
                      if (event && event.lnglat) {
                        map.panTo(event.lnglat);
                      }
                    });
                    map.addEventListener("moveend", reportCenter);
                    setTimeout(reportCenter, 250);

                    window.setMapCenter = function (latitude, longitude, nextZoom) {
                      var nextCenter = new T.LngLat(longitude, latitude);
                      map.centerAndZoom(
                        nextCenter,
                        nextZoom || map.getZoom()
                      );
                    };
                    postReady();
                  }

                  if (document.readyState === "complete") {
                    initMap();
                  } else {
                    window.addEventListener("load", initMap);
                  }
                })();
              </script>
            </body>
            </html>
            """
        }
    }
}
