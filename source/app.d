import websocket;
import std.socket;
import std.stdio;

void main()
{
	TcpSocket listener = new TcpSocket();
	listener.bind(new InternetAddress("0.0.0.0", 8080));
	listener.listen(1);
	writeln("Listening on 0.0.0.0:8080");
	Socket client = listener.accept();
	writeln("Client connected. Passing to WebSocket");

	ubyte[1024] buffer;
	client.receive(buffer);
	string request = cast(string)buffer;
	writeln(request);
	WebSocket websocket = WebSocket.server(client, request);
	writeln(websocket.socket.blocking);
	for (int i=0; i<3; i++) {
		auto message = new Message(websocket.frames);
		writeln("Payload ", message);
	}
	websocket.close();
}
