using System.ComponentModel;

namespace Repro;

public static class MauiProgram
{
	public static MauiApp CreateMauiApp() => MauiApp.CreateBuilder().UseMauiApp<App>().Build();
}

public class App : Application
{
	// CI picks the case; a plain run shows the bug
	public static string Case { get; set; } = Environment.GetEnvironmentVariable("REPRO_CASE") ?? "null";

	protected override Window CreateWindow(IActivationState? activationState) => new(new ArticlePage(Case));
}

public class ArticleViewModel : INotifyPropertyChanged
{
	public event PropertyChangedEventHandler? PropertyChanged;

	public string? Html
	{
		get;
		set
		{
			field = value;
			PropertyChanged?.Invoke(this, new(nameof(Html)));
		}
	}
}

public class ArticlePage : ContentPage
{
	const string ArticleText = "This is the article.";

	readonly string reproCase;
	readonly Label result = new() { Text = "Loading...", FontSize = 18, Padding = 16 };
	readonly ArticleViewModel viewModel = new() { Html = $"<html><body><h1>{ArticleText}</h1></body></html>" };
	readonly WebView webView = new();
	readonly TaskCompletionSource articleLoadedSource = new();

	public ArticlePage(string reproCase)
	{
		this.reproCase = reproCase;

		var source = new HtmlWebViewSource();
		// The workaround turns null into an empty string
		source.SetBinding(HtmlWebViewSource.HtmlProperty, static (ArticleViewModel x) => x.Html, targetNullValue: reproCase is "workaround" ? "" : null);

		webView.Navigated += (_, _) => articleLoadedSource.TrySetResult();
		webView.Source = source;
		BindingContext = viewModel;

		var grid = new Grid { RowDefinitions = { new RowDefinition(GridLength.Auto), new RowDefinition(GridLength.Star) } };
		grid.Add(result, 0, 0);
		grid.Add(webView, 0, 1);
		Content = grid;

		Loaded += async (_, _) => await OpenAndCloseArticle();

		ReproLog.Write($"case={reproCase} START");
	}

	async Task OpenAndCloseArticle()
	{
		await articleLoadedSource.Task;
		await Task.Delay(TimeSpan.FromSeconds(2));
		ReproLog.Write($"case={reproCase} OPEN text=\"{await ReadPageText()}\"");

		// The user closes the article
		viewModel.Html = reproCase switch
		{
			// The bug, and the same with the workaround in the binding
			"null" or "workaround" => null,
			// The control
			"empty" => "",
			_ => throw new ArgumentException($"Unknown case: {reproCase}")
		};
		await Task.Delay(TimeSpan.FromSeconds(3));

		var text = await ReadPageText();
		var isCleared = !text.Contains(ArticleText, StringComparison.Ordinal);
		ReproLog.Write($"case={reproCase} DONE cleared={(isCleared ? "yes" : "no")} text=\"{text}\"");

		result.Text = isCleared
			? "OK: the article is closed and the web view is empty."
			: "BUG: the article is closed, but the web view still shows it.";
	}

	async Task<string> ReadPageText() => await webView.EvaluateJavaScriptAsync("document.body.innerText") ?? "";
}

public static class ReproLog
{
	static readonly Lock fileLock = new();

	public static void Write(string message)
	{
		var line = $"HTMLREPRO {message}";
#if ANDROID
		Android.Util.Log.Info("HTMLREPRO", line);
#else
		Console.WriteLine(line);
#endif
		// A Windows app has no console, so CI reads a file
		if (Environment.GetEnvironmentVariable("REPRO_LOG") is string path)
		{
			lock (fileLock)
			{
				File.AppendAllText(path, line + Environment.NewLine);
			}
		}
	}
}
