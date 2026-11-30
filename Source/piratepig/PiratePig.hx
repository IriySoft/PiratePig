package piratepig;

import openfl.display.Bitmap;
import openfl.display.BitmapData;
import openfl.display.Sprite;
import openfl.events.Event;
import openfl.events.KeyboardEvent;
import openfl.events.MouseEvent;
import openfl.system.Capabilities;
import openfl.Assets;
import openfl.Lib;
import extension.ads.FakeAds;
import extension.ads.AdsI;
import openfl.geom.Point;
import openfl.geom.Rectangle;
import openfl.text.TextField;
import openfl.text.TextFormat;
import openfl.text.TextFormatAlign;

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
	
	public function new () {
		super ();
		initialize ();
		construct ();
		resize (stage.stageWidth, stage.stageHeight);
		stage.addEventListener (Event.RESIZE, stage_onResize);
		var fakeAds = new FakeAds();
		fakeAds.set_allow(true);
		fakeAds.set_reward(true);
		interstitialId = fakeAds.AddInterstitial();
		rewardedId = fakeAds.AddRewarded();
		ads = fakeAds;
		ads.set_on_inited(function(ok:Bool) {
			trace("on_inited: " + ok);
		});
		ads.set_on_show(function(id:Int, show:Bool) {
			trace("on_show -> id: " + id + ", show: " + show);
			if (show && stage != null) {
				drawPauseSprite(stage.stageWidth, stage.stageHeight);
			}
			pauseSprite.visible = show;
			Game.setPaused(show);
		});
		
		ads.set_on_reward(function(id:Int) {
			trace("on_reward -> id: " + id);
		});
		
		ads.set_on_error(function(id:Int, err:String) {
			trace("on_error -> id: " + id + ", err: " + err);
		});
		fakeAds.Init();
		lastTime = Lib.getTimer();
		addEventListener(Event.ENTER_FRAME, onEnterFrame);
		stage.addEventListener(MouseEvent.CLICK, onStageClick);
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
private function getinself():Rectangle {
	var tl:Point = Game.localToGlobal(new Point(0, 85));
	var br:Point = Game.localToGlobal(new Point(75 * 8, 85 + 75 * 8));
	if (parent != null) {
		tl = globalToLocal(tl);
		br = globalToLocal(br);
	}
	return new Rectangle(tl.x, tl.y, br.x - tl.x, br.y - tl.y);
}
private var isAdPaused:Bool = false;

private function setAdPaused(paused:Bool):Void {
	if (isAdPaused == paused) return;
	isAdPaused = paused;

	if (paused && stage != null) {
		drawPauseSprite(stage.stageWidth, stage.stageHeight);
	}
	if (pauseSprite != null) {
		pauseSprite.visible = paused;
	}
	if (Game != null) {
		Game.setPaused(paused);
	}
}

private function onStageClick(e:MouseEvent):Void {
	if (pauseSprite != null && pauseSprite.visible) return;
	if (ads == null || Game == null) return;
	var localPt:Point = globalToLocal(new Point(e.stageX, e.stageY));
	var px:Float = localPt.x;
	var py:Float = localPt.y;
	var w:Float = stage != null ? stage.stageWidth : width;
	var board:Rectangle = getinself();
	var midX:Float = w * 0.5;
	if (py >= 0 && py < board.y) {
		if (px < midX) {
			if (ads.IsAdReady(interstitialId)) {
				trace("Interstitial id = " + interstitialId);
				setAdPaused(true);
				ads.ShowAd(interstitialId);
			}
		} else {
			if (ads.IsAdReady(rewardedId)) {
				trace("Rewarded id = " + rewardedId);
				setAdPaused(true);
				ads.ShowAd(rewardedId);
			}
		}
		return;
	}
		trace("Баннер");
	}

	private function onEnterFrame(event:Event):Void {
		var now = Lib.getTimer();
		var dt = (now - lastTime) / 1000.0;
		lastTime = now;	
		if (ads != null) {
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
		Game = new PiratePigGame ();
		createPauseSprite();
	}
	private function resize (newWidth:Int, newHeight:Int):Void {
		Background.width = newWidth;
		Background.height = newHeight;	
		Game.resize (newWidth, newHeight);
		drawPauseSprite(newWidth, newHeight);
		Footer.scaleX = Game.currentScale;
		Footer.scaleY = Game.currentScale;
		Footer.x = newWidth / 2 - Footer.width / 2;
		Footer.y = newHeight - Footer.height;
	}
	private function stage_onResize (event:Event):Void {
		resize (stage.stageWidth, stage.stageHeight);
	}
}
