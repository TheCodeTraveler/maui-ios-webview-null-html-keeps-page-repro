# .NET MAUI: on iOS, a `WebView` keeps the old page when `HtmlWebViewSource.Html` becomes null

Reported as [dotnet/maui#42500](https://github.com/dotnet/maui/issues/42500).

```csharp
viewModel.Html = null; // bound to HtmlWebViewSource.Html
```

On iOS the old page stays on the screen. Android clears it.

## Run it

With an iOS simulator booted (on a Mac):

```sh
dotnet run -f net11.0-ios --device <simulator UDID>
```

The app shows an article and then closes it on its own. The app shows whether the web view still has the article, read with `document.body.innerText`.

## Results

| Case | `Html` | Android | iOS | Windows |
| --- | --- | --- | --- | --- |
| `null` | Becomes `null` | Cleared | **Old page stays** | Cleared |
| `empty` | Becomes `""` (control) | Cleared | Cleared | Cleared |
| `workaround` | Becomes `null`, binding has `targetNullValue: ""` | Cleared | Cleared | Cleared |

Versions: .NET SDK 11.0.100, workload set 11.0.100.1, Microsoft.Maui.Controls 11.0.20. Android API 36.1 emulator, iOS 27.2 simulator.

[CI run with these results](https://github.com/TheCodeTraveler/maui-ios-webview-null-html-keeps-page-repro/actions/runs/51906085514) (Windows: `windows-latest`, Windows Server 2025)
