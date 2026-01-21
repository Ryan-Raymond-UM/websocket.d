module websocket.message;

import std.algorithm;
import std.array;
import std.concurrency;
import std.socket;
import std.stdio;
import websocket.frame;

class Message
{
	public enum Type : uint {
		Text = 1,
		Binary = 2,
		Close = 8,
		Ping = 9,
		Pong = 10
	}

	public Type type;
	private Frame[] frames = [];

	/*this(Socket socket)
	{
		Frame frame = new Frame(socket);
		this.frames ~= frame;
		this.type = cast(Type)frame.opcode;
		//writeln("Got frame of type ", frame.opcode);
		while (!frame.FIN)
		{
			frame = new Frame(socket);
			//writeln("Got frame of type ", frame.opcode);
			this.frames ~= frame;
		}
		 
	}*/

	this(Generator!Frame frames) {
		foreach(frame; frames){
			this.frames ~= frame;
			if (frame.FIN) break;
		}
	}

	public @property ubyte[] payload()
	{
		return frames.map!(f => f.payload).join;
	}
}

/*class ControlMessage : Message
{
	invariant
	{
		assert(type == Type.Close || type == Type.Ping || type == Type.Pong);
	}
}

class DataMessage : Message
{
	invariant
	{
		assert(type == Type.Binary || type == Type.Text);
	}
}
*/
