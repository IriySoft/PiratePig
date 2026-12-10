package piratepig;

import openfl.display.Bitmap;
import openfl.display.Sprite;
import openfl.events.Event;
import openfl.events.MouseEvent;
import openfl.Assets;
import openfl.Lib;
import extension.ads.AdsI;
import extension.ads.YouTubePlayablesSdk;
import extension.ads.LaggedSdk;
import extension.ads.FakeAds;
import openfl.geom.Point;
import openfl.geom.Rectangle;
import openfl.text.TextField;
import openfl.text.TextFormat;
import openfl.text.TextFormatAlign;
import openfl.media.SoundMixer;
import openfl.media.SoundTransform;

class PiratePig extends Sprite {
	private var Background:Bitmap;
	private var Footer:Bitmap;
	private var Game:PiratePigGame;
	private var pauseSprite:Sprite;
	private var pauseLabel:TextField;
	private var ads:AdsI;
	private var interstitialId:Int = -1;
	private var rewardedId:Int = -1;
	private var lastTime:Int = 0;
	private var loadingFinishedSent_:Bool = false;
	private var pauseBtnSprite:Sprite;
	private var interstitialBtnSprite:Sprite;
	private var rewardedBtnSprite:Sprite;
	private var pauseWindowSprite:Sprite;
	private var pauseWindowLabel:TextField;

	private var isManualPaused:Bool = false;
	private var isSystemPaused:Bool = false;
	private var isAdPlaying:Bool = false;
	private var isSystemAudioEnabled:Bool = true;

	public function new () {
		super ();
		initialize ();
		construct ();
		initAds();

		if (stage != null) {
			TestUi();
		} else {
			addEventListener(Event.ADDED_TO_STAGE, onAddedToStageInitUi);
		}

		lastTime = Lib.getTimer();
		addEventListener(Event.ENTER_FRAME, onEnterFrame);

		if (stage != null) {
			resize(stage.stageWidth, stage.stageHeight);
			stage.addEventListener(Event.RESIZE, stage_onResize);
			stage.addEventListener(MouseEvent.CLICK, onStageClick, true);
		}
	}

	private function onAddedToStageInitUi(e:Event):Void {
		removeEventListener(Event.ADDED_TO_STAGE, onAddedToStageInitUi);
		TestUi();
		if (stage != null) {
			resize(stage.stageWidth, stage.stageHeight);
			stage.addEventListener(Event.RESIZE, stage_onResize);
			stage.addEventListener(MouseEvent.CLICK, onStageClick, true);
		}
	}

	private function TestUi():Void {
		pauseBtnSprite = createButton(70, 50, "P");
		pauseBtnSprite.addEventListener(MouseEvent.CLICK, onPauseButtonClick);
		addChild(pauseBtnSprite);

		interstitialBtnSprite = createButton(180, 75, "Interstitial");
		interstitialBtnSprite.addEventListener(MouseEvent.CLICK, onInterstitialButtonClick);
		addChild(interstitialBtnSprite);

		rewardedBtnSprite = createButton(180, 75, "Rewarded");
		rewardedBtnSprite.addEventListener(MouseEvent.CLICK, onRewardedButtonClick);
		addChild(rewardedBtnSprite);

		pauseWindowSprite = new Sprite();
		var boxW:Float = 260;
		var boxH:Float = 170;
		pauseWindowSprite.graphics.clear();
		pauseWindowSprite.graphics.lineStyle(4, 0x000000);
		pauseWindowSprite.graphics.beginFill(0xBDBDBD, 0.95);
		pauseWindowSprite.graphics.drawRect(0, 0, boxW, boxH);
		pauseWindowSprite.graphics.endFill();

		var tf:TextFormat = new TextFormat("_sans", 26, 0x0000FF, true);
		pauseWindowLabel = new TextField();
		pauseWindowLabel.defaultTextFormat = tf;
		pauseWindowLabel.text = "ПАУЗА";
		pauseWindowLabel.selectable = false;
		pauseWindowLabel.mouseEnabled = false;
		pauseWindowLabel.width = boxW - 24;
		pauseWindowLabel.height = 40;
		pauseWindowLabel.x = 14;
		pauseWindowLabel.y = 14;
		pauseWindowSprite.addChild(pauseWindowLabel);
		pauseWindowSprite.visible = false;
		addChild(pauseWindowSprite);

		layoutTestUi();
		refreshPauseState();
	}

	private static inline var BASE_WIDTH:Float = 800;
	private static inline var BASE_HEIGHT:Float = 600;

	private function buttonsVisible(visible:Bool):Void {
		if (pauseBtnSprite != null) pauseBtnSprite.visible = visible;
		if (interstitialBtnSprite != null) interstitialBtnSprite.visible = visible;
		if (rewardedBtnSprite != null) rewardedBtnSprite.visible = visible;
	}

	private function layoutTestUi():Void {
		var w:Float = stage != null ? stage.stageWidth : BASE_WIDTH;
		var h:Float = stage != null ? stage.stageHeight : BASE_HEIGHT;

		var topLeft:Point = globalToLocal(new Point(0, 0));
		var bottomRight:Point = globalToLocal(new Point(w, h));
		var viewW:Float = bottomRight.x - topLeft.x;
		var viewH:Float = bottomRight.y - topLeft.y;

		var uiScale:Float = Math.min(viewW / BASE_WIDTH, viewH / BASE_HEIGHT);
		if (uiScale <= 0) uiScale = 1;
		var margin:Float = 12 * uiScale;

		if (pauseBtnSprite != null) {
			pauseBtnSprite.scaleX = uiScale;
			pauseBtnSprite.scaleY = uiScale;
			pauseBtnSprite.x = topLeft.x + viewW * 0.56;
			pauseBtnSprite.y = topLeft.y + margin;
		}
		if (interstitialBtnSprite != null) {
			interstitialBtnSprite.scaleX = uiScale;
			interstitialBtnSprite.scaleY = uiScale;
			interstitialBtnSprite.x = topLeft.x + margin;
			interstitialBtnSprite.y = topLeft.y + viewH - 75 * uiScale - margin;
		}
		if (rewardedBtnSprite != null) {
			rewardedBtnSprite.scaleX = uiScale;
			rewardedBtnSprite.scaleY = uiScale;
			rewardedBtnSprite.x = topLeft.x + viewW - 180 * uiScale - margin;
			rewardedBtnSprite.y = topLeft.y + viewH - 75 * uiScale - margin;
		}
		if (pauseWindowSprite != null) {
			pauseWindowSprite.scaleX = uiScale;
			pauseWindowSprite.scaleY = uiScale;
			pauseWindowSprite.x = topLeft.x + (viewW - 260 * uiScale) * 0.5;
			pauseWindowSprite.y = topLeft.y + (viewH - 170 * uiScale) * 0.5;
		}
	}

	private function createButton(btnW:Float, btnH:Float, labelText:String):Sprite {
		var btn:Sprite = new Sprite();
		btn.buttonMode = true;
		btn.graphics.lineStyle(4, 0x800000);
		btn.graphics.beginFill(0xFF0000);
		btn.graphics.drawRect(0, 0, btnW, btnH);
		btn.graphics.endFill();

		var tf:TextFormat = new TextFormat("_sans", 18, 0x000000, true);
		var label:TextField = new TextField();
		label.defaultTextFormat = tf;
		label.text = labelText;
		label.selectable = false;
		label.mouseEnabled = false;
		label.width = btnW - 10;
		label.height = btnH - 10;
		label.x = 8;
		label.y = 8;
		btn.addChild(label);

		return btn;
	}

	private function onPauseButtonClick(e:MouseEvent):Void {
		if (isManualPaused || isSystemPaused || isAdPlaying) return;
		e.stopPropagation();
		isManualPaused = true;
		refreshPauseState();
	}

	private function onInterstitialButtonClick(e:MouseEvent):Void {
		if (isManualPaused || isSystemPaused || isAdPlaying) return;
		e.stopPropagation();
		if (ads != null && ads.IsAdReady(interstitialId)) {
			trace("Запуск Interstitial id = " + interstitialId);
			ads.ShowAd(interstitialId);
		}
	}

	private function onRewardedButtonClick(e:MouseEvent):Void {
		if (isManualPaused || isSystemPaused || isAdPlaying) return;
		e.stopPropagation();
		if (ads != null && ads.IsAdReady(rewardedId)) {
			trace("Запуск Rewarded id = " + rewardedId);
			ads.ShowAd(rewardedId);
		}
	}

public function notifyScoreChanged(score:Int):Void {
	var intScore:Int = Std.int(score);
	if (Std.isOfType(ads, YouTubePlayablesSdk)) {
		var ytSdk:YouTubePlayablesSdk = cast ads;
		ytSdk.SendScore(intScore);
		ytSdk.SaveCloudData('{"bestScore":' + intScore + '}');
	}
}

private function onStageClick(e:MouseEvent):Void {
		if (!isManualPaused) return;
		e.stopImmediatePropagation();
		if (isAdPlaying || isSystemPaused) return;
		isManualPaused = false;
		refreshPauseState();
	}

private function refreshPauseState():Void {
		var shouldPause:Bool = isAdPlaying || isSystemPaused || isManualPaused;
		buttonsVisible(!shouldPause);

		if (pauseSprite != null) {
			pauseSprite.visible = isAdPlaying;
			if (isAdPlaying && pauseSprite.parent == this) {
				setChildIndex(pauseSprite, numChildren - 1);
			}
		}

		if (pauseWindowSprite != null) {
			var showPauseBox:Bool = (isManualPaused || isSystemPaused) && !isAdPlaying;
			pauseWindowSprite.visible = showPauseBox;
			if (pauseWindowLabel != null) {
				pauseWindowLabel.text = isSystemPaused ? "ИГРА НА ПАУЗЕ" : "ПАУЗА";
			}
			if (showPauseBox && pauseWindowSprite.parent == this) {
				setChildIndex(pauseWindowSprite, numChildren - 1);
			}
		}

		if (Game != null) {
			Game.setPaused(shouldPause);
		}
		refreshAudioState();
	}

	private function refreshAudioState():Void {
		var enabled:Bool = isSystemAudioEnabled && !isAdPlaying && !isManualPaused && !isSystemPaused;
		SoundMixer.soundTransform = new SoundTransform(enabled ? 1.0 : 0.0);
	}

	private function createPauseSprite():Void {
		pauseSprite = new Sprite();
		pauseSprite.visible = false;
		pauseSprite.mouseEnabled = true;
		pauseSprite.mouseChildren = false;
		pauseLabel = new TextField();
		var tf = new TextFormat(null, 24, 0xFFFFFF, true);
		tf.align = TextFormatAlign.CENTER;
		pauseLabel.defaultTextFormat = tf;
		pauseLabel.text = "РЕКЛАМА, ИГРА НА ПАУЗЕ";
		pauseLabel.selectable = false;
		pauseLabel.mouseEnabled = false;
		pauseLabel.width = 360;
		pauseLabel.height = 70;
		pauseSprite.addChild(pauseLabel);
	}

	private function getScreenEdges():Rectangle {
		var boardLocalX:Float = 0;
		var boardLocalY:Float = 85;
		var boardLocalW:Float = 75 * 8;
		var boardLocalH:Float = 75 * 8;
		var topLeft:Point = Game.localToGlobal(new Point(boardLocalX, boardLocalY));
		var bottomRight:Point = Game.localToGlobal(new Point(boardLocalX + boardLocalW, boardLocalY + boardLocalH));
		topLeft = pauseSprite.parent != null ? pauseSprite.parent.globalToLocal(topLeft) : topLeft;
		bottomRight = pauseSprite.parent != null ? pauseSprite.parent.globalToLocal(bottomRight) : bottomRight;
		return new Rectangle(
			topLeft.x,
			topLeft.y,
			bottomRight.x - topLeft.x,
			bottomRight.y - topLeft.y
		);
	}

	private function drawPauseSprite(newWidth:Int, newHeight:Int):Void {
		var g = pauseSprite.graphics;
		g.clear();
		var board:Rectangle = getScreenEdges();
		var bLeft:Float = Math.max(0, board.x);
		var bTop:Float = Math.max(0, board.y);
		var bRight:Float = Math.min(newWidth, board.x + board.width);
		var bBottom:Float = Math.min(newHeight, board.y + board.height);
		g.beginFill(0x000000, 0.55);
		g.drawRect(0, 0, newWidth, bTop);
		g.drawRect(0, bBottom, newWidth, Math.max(0, newHeight - bBottom));
		g.drawRect(0, bTop, bLeft, Math.max(0, bBottom - bTop));
		g.drawRect(bRight, bTop, Math.max(0, newWidth - bRight), Math.max(0, bBottom - bTop));
		g.endFill();
		g.beginFill(0x000000, 1.0);
		g.drawRect(board.x, board.y, board.width, board.height);
		g.endFill();
		pauseLabel.x = board.x + (board.width - pauseLabel.width) / 2;
		pauseLabel.y = board.y + (board.height - pauseLabel.height) / 2;
	}

	private function onEnterFrame(event:Event):Void {
		var now = Lib.getTimer();
		var dt = (now - lastTime) / 1000.0;
		lastTime = now;
		if (ads != null) {
			if (!loadingFinishedSent_ && ads.IsInited()) {
				loadingFinishedSent_ = true;
				ads.GameLoadingFinished();
			}
			ads.Process(dt);
		}
	}

	private function construct ():Void {
		Footer.smoothing = true;
		addChild (Background);
		addChild (Footer);
		addChild (Game);
		addChild (pauseSprite);
	}

	private function initialize ():Void {
		Background = new Bitmap (Assets.getBitmapData ("images/background_tile.png"));
		Footer = new Bitmap (Assets.getBitmapData ("images/center_bottom.png"));
		Game = new PiratePigGame();
		Game.onScoreChanged = notifyScoreChanged;
		createPauseSprite();
	}

	private function resize (newWidth:Int, newHeight:Int):Void {
		Background.width = newWidth;
		Background.height = newHeight;
		Game.resize (newWidth, newHeight);
		drawPauseSprite(newWidth, newHeight);
		layoutTestUi();
		Footer.scaleX = Game.currentScale;
		Footer.scaleY = Game.currentScale;
		Footer.x = newWidth / 2 - Footer.width / 2;
		Footer.y = newHeight - Footer.height;
	}

	private function stage_onResize (event:Event):Void {
		resize (stage.stageWidth, stage.stageHeight);
	}

private function detectPlatform():String {
		#if html5
		#if SDK_LAGGED
		return "lagged";
		#elseif SDK_YOUTUBE
		return "youtube";
		#elseif SDK_FAKE
		return "fake";
		#end
		var hasLagged:Bool = js.Syntax.code("typeof window !== 'undefined' && typeof window.LaggedAPI !== 'undefined' && window.LaggedAPI !== null");
		if (hasLagged) return "lagged";

		var hasYt:Bool = js.Syntax.code("typeof window !== 'undefined' && typeof window.ytgame !== 'undefined' && window.ytgame !== null && window.ytgame.game !== null && typeof window.ytgame.game !== 'undefined'");
		if (hasYt) return "youtube";
		#end
		return "fake";
	}

	private function initAds():Void {
		var platform:String = detectPlatform();
		trace("Detected platform: " + platform);

		var yt:YouTubePlayablesSdk = null;
		var lagged:LaggedSdk = null;
		var fake:FakeAds = null;

		if (platform == "youtube") {
			yt = new YouTubePlayablesSdk();
			ads = yt;
			interstitialId = yt.AddInterstitial();
			rewardedId = yt.AddRewarded();
		} else if (platform == "lagged") {
			lagged = new LaggedSdk();
			ads = lagged;
			interstitialId = lagged.AddInterstitial();
			rewardedId = lagged.AddRewarded();
		} else {
			fake = new FakeAds();
			fake.set_allow(true);
			fake.set_reward(true);
			ads = fake;
			interstitialId = fake.AddInterstitial();
			rewardedId = fake.AddRewarded();
		}

		ads.UpdateInterstitialDenyTime(0);

		ads.set_on_inited(function(ok:Bool) {
			trace("on_inited: " + ok);
		});
		ads.set_on_show(function(id:Int, show:Bool) {
			trace("on_show -> id: " + id + ", show: " + show);
			if (show) {
				isAdPlaying = true;
			} else {
				isAdPlaying = false;
				isManualPaused = true;
			}
			refreshPauseState();

		});
		ads.set_on_reward(function(id:Int) {
			trace("on_reward -> id: " + id);
		});
		ads.set_on_error(function(id:Int, err:String) {
			trace("on_error -> id: " + id + ", err: " + err);
			isAdPlaying = false;
			refreshPauseState();
			refreshAudioState();
		});

		if (platform == "youtube" && yt != null) {
			yt.onSystemPause.connect(function() {
				isSystemPaused = true;
				refreshPauseState();
			});
			yt.onSystemResume.connect(function() {
				isSystemPaused = false;
				refreshPauseState();
			});
			yt.onAudioEnabledChange.connect(function(enabled:Bool) {
				isSystemAudioEnabled = enabled;
				refreshAudioState();
			});
			yt.Init();
			trace("youtube_inited");
		} else if (platform == "lagged" && lagged != null) {
			lagged.Init("lagdev_19", "ca-pub-1333919472996821");
			trace("lagged_inited");
		} else if (fake != null) {
			fake.Init();
			trace("fake_inited");
		}
	}
}