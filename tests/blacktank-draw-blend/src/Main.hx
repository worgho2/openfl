import openfl.display.Bitmap;
import openfl.display.BitmapData;
import openfl.display.BlendMode;
import openfl.display.Shape;
import openfl.display.Sprite;
import openfl.geom.Matrix;

/** BitmapData.draw with BlendMode.ERASE and ALPHA, as Flash does them: the target BitmapData is
    the layer, ERASE multiplies its alpha by one minus the source's, ALPHA by the source's. And the
    stage keeps the upstream behaviour (4f7fc038): without a draw, ERASE and ALPHA are not mapped. */
class Main extends Sprite
{
	var failures:Array<String> = [];
	var checks = 0;

	public function new()
	{
		super();

		eraseWithAnOpaqueBitmap();
		eraseWithAHalfTransparentBitmap();
		eraseWithAShape();
		eraseKeepsTheColor();
		alphaWithAHalfTransparentBitmap();
		aNormalDrawAfterAnErase();
		theStageIsUnchanged();

		var passed = failures.length == 0;
		trace((passed ? "PASS" : "FAIL") + " " + (checks - failures.length) + "/" + checks);
		#if js
		Reflect.setField(js.Browser.window, "testResult", {passed: passed, checks: checks, failures: failures});
		#end
	}

	function eraseWithAnOpaqueBitmap():Void
	{
		var target = new BitmapData(8, 8, true, 0xFFFF0000);
		var brush = new Bitmap(new BitmapData(4, 4, true, 0xFF00FF00));
		target.draw(brush, new Matrix(1, 0, 0, 1, 2, 2), null, BlendMode.ERASE);
		checkAlpha("erase, opaque brush, under it", target, 3, 3, 0, 0);
		checkAlpha("erase, opaque brush, beside it", target, 0, 0, 0xFF, 0);
		checkAlpha("erase, opaque brush, past it", target, 6, 6, 0xFF, 0);
	}

	function eraseWithAHalfTransparentBitmap():Void
	{
		var target = new BitmapData(4, 4, true, 0xFF0000FF);
		var brush = new Bitmap(new BitmapData(4, 4, true, 0x80FFFFFF));
		target.draw(brush, null, null, BlendMode.ERASE);
		// 255 * (1 - 128/255) = 127
		checkAlpha("erase, half transparent brush", target, 1, 1, 127, 1);
	}

	function eraseWithAShape():Void
	{
		var target = new BitmapData(8, 8, true, 0xFF00FF00);
		var shape = new Shape();
		shape.graphics.beginFill(0x123456);
		shape.graphics.drawRect(0, 0, 4, 8);
		shape.graphics.endFill();
		target.draw(shape, null, null, BlendMode.ERASE);
		checkAlpha("erase, vector shape, under it", target, 1, 4, 0, 0);
		checkAlpha("erase, vector shape, beside it", target, 6, 4, 0xFF, 0);
	}

	function eraseKeepsTheColor():Void
	{
		var target = new BitmapData(4, 4, true, 0xFF336699);
		var brush = new Bitmap(new BitmapData(4, 4, true, 0x80000000));
		target.draw(brush, null, null, BlendMode.ERASE);
		var c = target.getPixel(1, 1);
		check("erase keeps the colour where alpha is left (" + StringTools.hex(c, 6) + ")",
			near(c >> 16 & 0xFF, 0x33, 2) && near(c >> 8 & 0xFF, 0x66, 2) && near(c & 0xFF, 0x99, 2));
	}

	function alphaWithAHalfTransparentBitmap():Void
	{
		var target = new BitmapData(4, 4, true, 0xFFFF0000);
		var source = new Bitmap(new BitmapData(4, 4, true, 0x80000000));
		target.draw(source, null, null, BlendMode.ALPHA);
		// 255 * 128/255 = 128, the colour kept
		checkAlpha("alpha, half transparent source", target, 1, 1, 128, 1);
		var c = target.getPixel(1, 1);
		check("alpha keeps the colour (" + StringTools.hex(c, 6) + ")", near(c >> 16 & 0xFF, 0xFF, 2) && (c & 0xFFFF) < 0x0202);
	}

	function aNormalDrawAfterAnErase():Void
	{
		// The composite operation of the ERASE must not stay on the BitmapData's context.
		var target = new BitmapData(8, 8, true, 0xFFFF0000);
		target.draw(new Bitmap(new BitmapData(2, 2, true, 0xFF000000)), null, null, BlendMode.ERASE);
		target.draw(new Bitmap(new BitmapData(4, 4, true, 0xFF00FF00)), new Matrix(1, 0, 0, 1, 4, 4), null, BlendMode.NORMAL);
		checkAlpha("a normal draw after an erase paints", target, 5, 5, 0xFF, 0);
		check("a normal draw after an erase paints green (" + StringTools.hex(target.getPixel(5, 5), 6) + ")", target.getPixel(5, 5) == 0x00FF00);
		checkAlpha("the erase before it stays", target, 1, 1, 0, 0);
	}

	@:access(openfl.display.CanvasRenderer)
	function theStageIsUnchanged():Void
	{
		#if (js && html5)
		var canvas = js.Browser.document.createCanvasElement();
		var renderer = new openfl.display.CanvasRenderer(cast canvas.getContext("2d"));
		renderer.__setBlendMode(BlendMode.ERASE);
		check("stage: ERASE without a draw is source-over (" + renderer.context.globalCompositeOperation + ")",
			renderer.context.globalCompositeOperation == "source-over");
		renderer.__setBlendMode(BlendMode.ALPHA);
		check("stage: ALPHA without a draw is source-over (" + renderer.context.globalCompositeOperation + ")",
			renderer.context.globalCompositeOperation == "source-over");
		#end
	}

	function checkAlpha(name:String, bd:BitmapData, x:Int, y:Int, want:Int, tolerance:Int):Void
	{
		var got = bd.getPixel32(x, y) >>> 24;
		check(name + ": alpha " + got + ", want " + want, near(got, want, tolerance));
	}

	function check(name:String, ok:Bool):Void
	{
		checks++;
		if (!ok) failures.push(name);
		trace((ok ? "ok   " : "FAIL ") + name);
	}

	static function near(a:Int, b:Int, tolerance:Int):Bool
	{
		return a >= b - tolerance && a <= b + tolerance;
	}
}
