module websocket.websocket;

import std.base64;
import std.concurrency;
import std.digest.sha;
import std.format;
import std.regex;
import std.socket;
import std.stdio;
import std.string;
import httparsed;
import websocket.frame;
import websocket.message;

/*	This library can be used in WebSocket clients and servers.
	
	To accept incoming WebSocket requests (as in a server) the HTTP server
	needs to watch for HTTP requests containing the Upgrade: websocket header.
	Once it receives that request, it will pass the TCP socket and the HTTP
	request to the "server" method. This method will handle negotiation and
	attempt to open a WebSocket.
 */

class WebSocket
{
	private static string signature = "258EAFA5-E914-47DA-95CA-C5AB0DC85B11";
	private static auto pattern = regex(r"Sec-WebSocket-Key:\s*(.+?)(\r\n|$)", "i");
	public Socket socket;
	public Generator!Frame frames;
	public Generator!Message messages;

	// Method to create a WebSocket object after negotiation is complete
	this(Socket socket)
	{
		this.socket = socket;
		this.frames = new Generator!Frame({
			while (true) {
				Frame frame = new Frame(socket);
				if (frame is null) return;
				writeln(frame.to_bytes());
				yield(frame);
			}
		});
		this.messages = new Generator!Message({
			while (true) {
				Message message = new Message(this.frames);
				yield(message);
			}
		});
	}

	// Method to initiate negotation as a client
	static WebSocket client(Socket socket)
	{
		// Negotiate
		return new WebSocket(socket);
	}

	// Method to handle negotiation as a server
	static WebSocket server(Socket socket, string request)
	{
		string sec_websocket_key = matchFirst(request, WebSocket.pattern)[1];
		writeln(sec_websocket_key);
		string sec_websocket_accept = Base64.encode(sha1Of((sec_websocket_key ~ WebSocket.signature).representation));
		writeln(sec_websocket_accept);
		string _template = "HTTP/1.1 101 Switching Protocols\nUpgrade: websocket\nSec-WebSocket-Accept: %s\n\n";
		string message = format(_template, sec_websocket_accept);
		writeln(message);
		socket.send(message.representation);
		return new WebSocket(socket);
	}

	// Closes the WebSocket connection, optionally leaving TCP connection alive
	void close(bool keep_alive = false)
	{
		// Send teardown request
		this.send(Frame.make_close());
		// Await response
		Frame response = new Frame(this.socket);
		writeln(response);

		if (!keep_alive)
			this.socket.close();
	}

	public void send(Frame frame)
	{
		this.socket.send(frame.to_bytes());
	}

}
