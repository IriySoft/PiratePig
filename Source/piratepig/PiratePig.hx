package piratepig;

import openfl.display.Bitmap;
import openfl.display.Sprite;
import openfl.events.Event;
import openfl.events.MouseEvent;
import openfl.Assets;
import openfl.Lib;
import extension.ads.AdsI;
#if ISF_YOUTUBE_SDK
import extension.ads.YouTubePlayablesSdk;
#elseif ISF_LAGGED_SDK
import extension.ads.LaggedSdk;
#elseif ISF_FAKE_ADS
import extension.ads.FakeAds;
#end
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
	//private var pauseSprite:Sprite;
	//private var pauseLabel:TextField;
	private var ads:AdsI;
	#if ISF_YOUTUBE_SDK
	var adModule: YouTubePlayablesSdk = null;
	#elseif ISF_LAGGED_SDK
	var adModule: LaggedSdk = null;
	#elseif ISF_FAKE_ADS
	var adModule: FakeAds = null;
	#end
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
	//private var isSystemPaused:Bool = false;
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
			pauseWindowSprite.y = topLeft.y + 10;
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
		if (isManualPaused || isAdPlaying) return;
		e.stopPropagation();
		isManualPaused = true;
		refreshPauseState();
	}

	private function onInterstitialButtonClick(e:MouseEvent):Void {
		if (isManualPaused || isAdPlaying) return;
		e.stopPropagation();
		if (ads != null && ads.IsAdReady(interstitialId)) {
			trace("Запуск Interstitial id = " + interstitialId);
			ads.ShowAd(interstitialId);
		}
	}

	private function onRewardedButtonClick(e:MouseEvent):Void {
		if (isManualPaused || isAdPlaying) return;
		e.stopPropagation();
		if (ads != null && ads.IsAdReady(rewardedId)) {
			trace("Запуск Rewarded id = " + rewardedId);
			ads.ShowAd(rewardedId);
		}
	}

var gameScore: Int = 0;
public function notifyScoreChanged(score: Int):Void {
	gameScore = score;
	#if ISF_YOUTUBE_SDK
	//adModule.SendScore(score);
	#end
	/*
	if (Std.isOfType(ads, YouTubePlayablesSdk)) {
		var ytSdk:YouTubePlayablesSdk = cast ads;
		ytSdk.SendScore(intScore);
		ytSdk.SaveCloudData('{"bestScore":' + intScore + '}');
	}*/
}

private function onStageClick(e:MouseEvent):Void {
		if (!isManualPaused) return;
		e.stopImmediatePropagation();
		if (isAdPlaying) return;
		isManualPaused = false;
		refreshPauseState();
	}

private function refreshPauseState():Void {
		var shouldPause:Bool = isAdPlaying || isManualPaused;
		buttonsVisible(!shouldPause);

		/*
		if (pauseSprite != null) {
			pauseSprite.visible = isAdPlaying;
			if (isAdPlaying && pauseSprite.parent == this) {
				setChildIndex(pauseSprite, numChildren - 1);
			}
		}*/

		if (pauseWindowSprite != null) {
			var showPauseBox:Bool = isManualPaused || isAdPlaying;

			#if ISF_YOUTUBE_SDK
			if (!pauseWindowSprite.visible && showPauseBox) {
				adModule.SendScore(gameScore);
				adModule.SaveCloudData('{"bestScore":' + gameScore + '}');
			}
			#end

			pauseWindowSprite.visible = showPauseBox;
			if (pauseWindowLabel != null) {
				pauseWindowLabel.text = "ПАУЗА";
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
		var enabled:Bool = isSystemAudioEnabled && !isAdPlaying && !isManualPaused;
		SoundMixer.soundTransform = new SoundTransform(enabled ? 1.0 : 0.0);
	}

	/*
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
	} */

	private function getScreenEdges():Rectangle {
		var boardLocalX:Float = 0;
		var boardLocalY:Float = 85;
		var boardLocalW:Float = 75 * 8;
		var boardLocalH:Float = 75 * 8;
		var topLeft:Point = Game.localToGlobal(new Point(boardLocalX, boardLocalY));
		var bottomRight:Point = Game.localToGlobal(new Point(boardLocalX + boardLocalW, boardLocalY + boardLocalH));
		//topLeft = pauseSprite.parent != null ? pauseSprite.parent.globalToLocal(topLeft) : topLeft;
		//bottomRight = pauseSprite.parent != null ? pauseSprite.parent.globalToLocal(bottomRight) : bottomRight;
		return new Rectangle(
			topLeft.x,
			topLeft.y,
			bottomRight.x - topLeft.x,
			bottomRight.y - topLeft.y
		);
	}

	/*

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
	}*/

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
		//addChild (pauseSprite);
	}

	private function initialize ():Void {
		Background = new Bitmap (Assets.getBitmapData ("images/background_tile.png"));
		Footer = new Bitmap (Assets.getBitmapData ("images/center_bottom.png"));
		Game = new PiratePigGame();
		Game.onScoreChanged = notifyScoreChanged;
		//createPauseSprite();
	}

	private function resize (newWidth:Int, newHeight:Int):Void {
		Background.width = newWidth;
		Background.height = newHeight;
		Game.resize (newWidth, newHeight);
		//drawPauseSprite(newWidth, newHeight);
		layoutTestUi();
		Footer.scaleX = Game.currentScale;
		Footer.scaleY = Game.currentScale;
		Footer.x = newWidth / 2 - Footer.width / 2;
		Footer.y = newHeight - Footer.height;
	}

	private function stage_onResize (event:Event):Void {
		resize (stage.stageWidth, stage.stageHeight);
	}

	private function initAds():Void {

		#if ISF_YOUTUBE_SDK
		adModule = new YouTubePlayablesSdk();
		interstitialId = adModule.AddInterstitial();
		rewardedId = adModule.AddRewarded();
		ads = adModule;
		#elseif ISF_LAGGED_SDK
		adModule = new LaggedSdk();
		interstitialId = adModule.AddInterstitial();
		rewardedId = adModule.AddRewarded();
		ads = adModule;
		#elseif ISF_FAKE_ADS
		adModule = new FakeAds()
			.set_allow(true);
		interstitialId = adModule.AddInterstitial();
		rewardedId = adModule.AddRewarded();
		ads = adModule;
		#else
		return;
		#end
	
		ads.set_on_inited(function (ok:Bool) {trace("on_inited: " + ok);});
		ads.set_on_show(function(id:Int, show:Bool) {
			trace("on_show -> id: " + id + ", show: " + show);
			if (show) {
				isAdPlaying = true;
			} else {
				isAdPlaying = false;
				isManualPaused = true;
			}
			refreshPauseState();
			refreshAudioState();
		});
		ads.set_on_reward(function(id:Int) {
			trace("on_reward -> id: " + id);
		});
		ads.set_on_error(function(id:Int, err:String) {
			trace("on_error -> id: " + id + ", err: " + err);
		});

		#if ISF_YOUTUBE_SDK
		adModule.Init();
		#elseif ISF_LAGGED_SDK
		adModule.Init("lagdev_19", "ca-pub-1333919472996821");
		#elseif ISF_FAKE_ADS
		adModule.Init();
		#end
		ads.GameLoadingStart();		
	}
}