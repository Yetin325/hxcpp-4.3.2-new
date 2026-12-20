package gc;

import utest.Test;
import utest.Assert;
import haxe.io.Bytes;
import cpp.vm.Gc;
import cpp.vm.WeakRef;
import haxe.ds.IntMap;

class CustomObject {
	public function new():Void {}
}

private class GcArrayEntry {
	public final id:Int;

	public function new(id:Int) {
		this.id = id;
	}
}

class TestGC extends Test {
	function createDummy(val:Dynamic):Dynamic {
      return { dummy: val };
   }

	function gc():Dynamic {
      Gc.run(true);
		return Gc.getNextZombie();
	}

	/**
		For avoiding the simple call being optimized in some way.
	*/
	function create(f:Void->Void):Void {
		f();
      clearStack(10);
	}

   function clearStack(count:Int, ?nothing:Dynamic):Dynamic
   {
      if (count==0)
         return 0;
      return clearStack(count-1);
   }


	function createAbc():Void {
		var object = { test: "abc" };
		Gc.doNotKill(object);
	}
	public function testObject():Void {
		create(createAbc);
		var zombie:Dynamic = gc();
		Assert.notNull(zombie);
		Assert.equals("abc", zombie.test);
		Assert.isNull(gc());
	}

   // Null<int> for numbers < 256 are special cases
   // Infact, there are no guarantees that Null<Int> will be actual objects in the future
   /*
	function create1234():Void {
		var object:Null<Int> = 1234;
		Gc.doNotKill(object);
	};
	public function testBoxedInt():Void {
		create(create1234);
		var zombie:Dynamic = gc();
		assertTrue(zombie != null);
		assertEquals(1234, zombie);
		assertTrue(gc() == null);
	}
   */

	function createFunction():Void {
		var object = function() return "abc";
		Gc.doNotKill(object);
	};
	public function testFunc():Void {
		create(createFunction);
		var zombie:Dynamic = gc();
		Assert.notNull(zombie);
		Assert.equals("abc", zombie());
		Assert.isNull(gc());
	}

	function createCustom():Void {
		var object = new CustomObject();
		Gc.doNotKill(object);
	};
	public function testCustomObject():Void {
		create(createCustom);
		var zombie = gc();
		Assert.notNull(zombie);
		Assert.isOfType(zombie, CustomObject);
		Assert.isNull(gc());
	}

	function createBytes():Void {
		var object = Bytes.alloc(1);
		Gc.doNotKill(object);
	};
	public function testBytes():Void {
		create(createBytes);
		var zombie = gc();
		Assert.notNull(zombie);
		Assert.isOfType(zombie, Bytes);
		Assert.isNull(gc());
	}

	function makeObjectArray(length:Int, firstId:Int, references:IntMap<WeakRef<GcArrayEntry>>):Array<GcArrayEntry> {
		var values:Array<GcArrayEntry> = [];
		for (index in 0...length) {
			switch (index & 7) {
				case 1: values.push(values[0]);
				case 2: values.push(null);
				default:
					var value = new GcArrayEntry(firstId + index);
					values.push(value);
					references.set(value.id, new WeakRef(value));
			}
		}
		return values;
	}

	public function testObjectArrayMarking():Void {
		var lengths = [4095, 4096, 4113, 16383, 16384, 16417, 49169];
		var references = new IntMap<WeakRef<GcArrayEntry>>();
		var arrays = [for (arrayIndex in 0...lengths.length) makeObjectArray(lengths[arrayIndex], arrayIndex << 16, references)];
		clearStack(10);
		Gc.run(true);

		for (arrayIndex in 0...lengths.length) {
			var length = lengths[arrayIndex];
			var values = arrays[arrayIndex];
			if (values == null || values.length != length) {
				Assert.fail('Missing object array of length $length after GC');
				return;
			}

			for (index in 0...length) {
				var value = values[index];
				var position = index & 7;
				var valid = switch (position) {
					case 1: value != null && value == values[0];
					case 2: value == null;
					default:
						var id = (arrayIndex << 16) + index;
						var reference = references.get(id);
						value != null && value.id == id && reference != null && reference.get() == value;
				};
				if (!valid) {
					Assert.fail('Invalid object at $index in array of length $length after GC');
					return;
				}
			}
		}
		Assert.pass();
	}

	public function testBigStack():Void {
		Assert.isTrue( TestBigStack.test() );
   	}

   #if !cppia
	public function testConstStrings():Void {
		// Const strings void Gc overhead
		var strings = new Array<String>();
		strings.push( haxe.Resource.getString("TestMain.hx") );
		strings.push( "some string" );
		var chars = "abc123";
		// Optimization for single chars...
		for(c in 0...chars.length)
		strings.push( chars.substr(c,1) );
		for(string in strings)
		Assert.isTrue( untyped __global__.__hxcpp_is_const_string(string) );
		Gc.run(true);
		for(string in strings)
		Assert.isTrue( untyped __global__.__hxcpp_is_const_string(string) );

		var strings = new Array<String>();
		strings.push( haxe.Resource.getString("TestMain.hx").substr(10) );
		strings.push( "some string" + chars );
		for(c in 0...chars.length-1)
			strings.push( chars.substr(c,2) );

		for(string in strings)
			Assert.isFalse( untyped __global__.__hxcpp_is_const_string(string) );
   }
   #end
}
