module websocket.frame;

import std.algorithm;
import std.bitmanip;
import std.range;
import std.socket;
import std.stdio;

class Frame
{
	public enum Opcode : ubyte
	{
		Continuation = 0,
		Text = 1,
		Binary = 2,
		Close = 8,
		Ping = 9,
		Pong = 10
	}

	public bool FIN, RSV1=false, RSV2=false, RSV3=false, masked;
	public Opcode opcode;
	public ubyte[] masking_key;
	public ubyte[] payload;

	this() {}

	this(Socket socket)
	{
		// Read all the frame's bytes from the socket.
		ubyte[2] header;
		ubyte[] payload_length;
		ubyte[] masking_key;
		ubyte[] payload;

		payload.length = header[1] & 0x7F;
		if (payload.length == 126) {
			payload_length.length = 2;
			socket.receive(payload_length);
			payload.length = *cast(ushort*)payload_length.ptr;
		} else if (payload.length == 127) {
			payload_length.length = 8;
			socket.receive(payload_length);
			payload.length = *cast(ulong*)payload_length.ptr;
		} else {
			payload_length.length = 0;
		}
			
		bool masked = (header[1] >> 7) & 1;
		if (masked) {
			masking_key.length = 4;
			socket.receive(masking_key);
		} else {
			masking_key.length = 0;
		}
		
		socket.receive(payload);
		ubyte[] bytes = header ~ payload_length ~ masking_key ~ payload;
		return this(bytes);
	}

	this(ubyte[] bytes)
	{
		this.FIN = (bytes[0] >> 7) & 1;
		this.RSV1 = (bytes[0] >> 6) & 1;
		this.RSV2 = (bytes[0] >> 5) & 1;
		this.RSV3 = (bytes[0] >> 4) & 1;
		this.opcode = cast(Frame.Opcode)(bytes[0] & 0X0F);
		this.masked = (bytes[1] >> 7) & 1;
		this.payload.length = bytes[1] & 0x7F; // Assume short payloads for now
		if (this.payload.length == 126) {
			this.payload.length = *cast(ushort*)bytes[2 .. 4].ptr;
		} else if (this.payload.length == 127) {
			this.payload.length = *cast(ulong*)bytes[2 .. 10].ptr;
		}
		if (this.masked) {
			this.masking_key = bytes[$-this.payload.length-4..$-this.payload.length];
		} else {
			this.masking_key = [];
		}
		
		this.payload = bytes[$ - this.payload.length .. $];
		if (this.masked)
		{
			this.payload = Frame.mask(this.masking_key, this.payload);
		}

		assert(this.to_bytes() == bytes);
	}

	public ubyte[] to_bytes()
	{
		// Recreate original bytes from Frame object.
		// We can use this as a sanity check.
		// Don't get stuck in an infinite loop, though.
		ubyte[] bytes = new ubyte[2];

		bytes[0] = cast(ubyte)((this.FIN << 7) + (this.RSV1 << 6)
				 + (this.RSV2 << 5) + (this.RSV3 << 4) + this.opcode);
		bytes[1] = cast(ubyte)((this.masked << 7));

		auto payload_length = payload.length;
		if (this.payload.length > ushort.max) {
			bytes[1] += 127;
			bytes = bytes ~ (cast(ubyte*)&payload_length)[0 .. 8];
		} else if (this.payload.length > 125) {
			bytes[1] += 126;
			bytes = bytes ~ (cast(ubyte*)&payload_length)[0 .. 2];
		} else {
			bytes[1] += payload.length;
		}

		if (this.masked) {
			bytes = bytes~this.masking_key~Frame.mask(this.masking_key, this.payload);
		} else {
			bytes = bytes ~ this.payload;
		}
		
		return bytes.dup;
		
	}

	public static Frame make_close()
	{
		Frame frame = new Frame();
		frame.FIN = true;
		frame.masked = false;
		frame.opcode = Frame.Opcode.Close;
		frame.payload.length = 0;
		writeln(frame.to_bytes());
		return frame;
	}

	public static ubyte[] mask(ubyte[] masking_key, ubyte[] payload)
	{
		ubyte[] masked = new ubyte[payload.length];
		for (size_t i = 0; i < payload.length; i++)
			masked[i] = payload[i] ^ masking_key[i % 4];
		return masked;
	}
}
