package com.vi6games.nearby;

import android.Manifest;
import android.app.Activity;
import android.content.pm.PackageManager;
import android.os.Build;
import android.util.ArraySet;


import com.google.android.gms.nearby.Nearby;
import com.google.android.gms.nearby.connection.AdvertisingOptions;
import com.google.android.gms.nearby.connection.ConnectionInfo;
import com.google.android.gms.nearby.connection.ConnectionLifecycleCallback;
import com.google.android.gms.nearby.connection.ConnectionResolution;
import com.google.android.gms.nearby.connection.ConnectionsClient;
import com.google.android.gms.nearby.connection.ConnectionsStatusCodes;
import com.google.android.gms.nearby.connection.DiscoveredEndpointInfo;
import com.google.android.gms.nearby.connection.DiscoveryOptions;
import com.google.android.gms.nearby.connection.EndpointDiscoveryCallback;
import com.google.android.gms.nearby.connection.Payload;
import com.google.android.gms.nearby.connection.PayloadCallback;
import com.google.android.gms.nearby.connection.PayloadTransferUpdate;
import com.google.android.gms.nearby.connection.Strategy;

import org.godotengine.godot.Godot;
import org.godotengine.godot.plugin.GodotPlugin;
import org.godotengine.godot.plugin.SignalInfo;
import org.godotengine.godot.plugin.UsedByGodot;

import java.util.ArrayList;
import java.util.List;
import java.util.Set;

/**
 * Wildmap's bridge to Google Nearby Connections. One phone advertises a room,
 * the others discover it and connect (star: everyone talks to the host).
 * Everything is offline: Bluetooth, BLE and Wi-Fi Direct/hotspot, chosen by Nearby.
 * The game side is scripts/nearby_peer.gd, which turns this into a Godot MultiplayerPeer.
 */
public class WildmapNearby extends GodotPlugin {
    private static final Strategy STRATEGY = Strategy.P2P_STAR;
    private ConnectionsClient client;
    private String localName = "Player";

    public WildmapNearby(Godot godot) {
        super(godot);
    }

    @Override
    public String getPluginName() {
        return "WildmapNearby";
    }

    @Override
    public Set<SignalInfo> getPluginSignals() {
        Set<SignalInfo> s = new ArraySet<>();
        s.add(new SignalInfo("endpoint_found", String.class, String.class));
        s.add(new SignalInfo("endpoint_lost", String.class));
        s.add(new SignalInfo("connected", String.class, String.class));
        s.add(new SignalInfo("disconnected", String.class));
        s.add(new SignalInfo("connect_failed", String.class, String.class));
        s.add(new SignalInfo("payload", String.class, byte[].class));
        s.add(new SignalInfo("error", String.class));
        return s;
    }

    private ConnectionsClient cc() {
        if (client == null) {
            Activity a = getActivity();
            if (a != null) client = Nearby.getConnectionsClient(a);
        }
        return client;
    }

    private String serviceId() {
        Activity a = getActivity();
        return (a != null ? a.getPackageName() : "com.vi6games.wildgame") + ".rooms";
    }

    private void emit(String name, Object... args) {
        runOnRenderThread(() -> emitSignal(name, args));
    }

    // ------------------------------------------------------------ permissions

    private String[] needed() {
        List<String> p = new ArrayList<>();
        if (Build.VERSION.SDK_INT >= 31) {
            p.add(Manifest.permission.BLUETOOTH_SCAN);
            p.add(Manifest.permission.BLUETOOTH_ADVERTISE);
            p.add(Manifest.permission.BLUETOOTH_CONNECT);
        }
        if (Build.VERSION.SDK_INT >= 33) {
            p.add(Manifest.permission.NEARBY_WIFI_DEVICES);
        } else {
            p.add(Manifest.permission.ACCESS_FINE_LOCATION);
        }
        return p.toArray(new String[0]);
    }

    /** True when every permission Nearby needs on this Android version is granted. */
    @UsedByGodot
    public boolean hasPermissions() {
        Activity a = getActivity();
        if (a == null) return false;
        for (String p : needed()) {
            if (a.checkSelfPermission(p) != PackageManager.PERMISSION_GRANTED) return false;
        }
        return true;
    }

    /** Shows Android's permission prompts (Nearby devices / location). */
    @UsedByGodot
    public void requestPermissions() {
        Activity a = getActivity();
        if (a != null) a.requestPermissions(needed(), 4780);
    }

    // ------------------------------------------------------------ rooms

    @UsedByGodot
    public void startHosting(String roomName) {
        localName = roomName;
        if (cc() == null) { emit("error", "no activity"); return; }
        AdvertisingOptions o = new AdvertisingOptions.Builder().setStrategy(STRATEGY).build();
        cc().startAdvertising(roomName, serviceId(), lifecycle, o)
            .addOnFailureListener(e -> emit("error", "advertise: " + e.getMessage()));
    }

    @UsedByGodot
    public void startLooking(String playerName) {
        localName = playerName;
        if (cc() == null) { emit("error", "no activity"); return; }
        DiscoveryOptions o = new DiscoveryOptions.Builder().setStrategy(STRATEGY).build();
        cc().startDiscovery(serviceId(), discovery, o)
            .addOnFailureListener(e -> emit("error", "discover: " + e.getMessage()));
    }

    @UsedByGodot
    public void stopLooking() {
        if (cc() != null) cc().stopDiscovery();
    }

    @UsedByGodot
    public void joinRoom(String endpointId) {
        if (cc() == null) return;
        cc().stopDiscovery();
        cc().requestConnection(localName, endpointId, lifecycle)
            .addOnFailureListener(e -> emit("connect_failed", endpointId, String.valueOf(e.getMessage())));
    }

    @UsedByGodot
    public void send(String endpointId, byte[] data) {
        if (cc() == null) return;
        cc().sendPayload(endpointId, Payload.fromBytes(data));
    }

    @UsedByGodot
    public void kick(String endpointId) {
        if (cc() != null) cc().disconnectFromEndpoint(endpointId);
    }

    /** Leave the room: stop advertising/discovery and drop every connection. */
    @UsedByGodot
    public void stopAll() {
        if (cc() == null) return;
        cc().stopAdvertising();
        cc().stopDiscovery();
        cc().stopAllEndpoints();
    }

    @UsedByGodot
    public int maxPacket() {
        return ConnectionsClient.MAX_BYTES_DATA_SIZE;
    }

    // ------------------------------------------------------------ callbacks

    private final EndpointDiscoveryCallback discovery = new EndpointDiscoveryCallback() {
        @Override
        public void onEndpointFound(String id, DiscoveredEndpointInfo info) {
            emit("endpoint_found", id, info.getEndpointName());
        }

        @Override
        public void onEndpointLost(String id) {
            emit("endpoint_lost", id);
        }
    };

    private final PayloadCallback payloads = new PayloadCallback() {
        @Override
        public void onPayloadReceived(String id, Payload p) {
            if (p.getType() == Payload.Type.BYTES && p.asBytes() != null) {
                emit("payload", id, p.asBytes());
            }
        }

        @Override
        public void onPayloadTransferUpdate(String id, PayloadTransferUpdate u) {
        }
    };

    private final java.util.Map<String, String> names = new java.util.HashMap<>();

    private final ConnectionLifecycleCallback lifecycle = new ConnectionLifecycleCallback() {
        @Override
        public void onConnectionInitiated(String id, ConnectionInfo info) {
            // Rooms are open to anyone nearby who chose to join: accept on both sides.
            names.put(id, info.getEndpointName());
            cc().acceptConnection(id, payloads);
        }

        @Override
        public void onConnectionResult(String id, ConnectionResolution r) {
            if (r.getStatus().getStatusCode() == ConnectionsStatusCodes.STATUS_OK) {
                String n = names.get(id);
                emit("connected", id, n != null ? n : "");
            } else {
                emit("connect_failed", id, String.valueOf(r.getStatus().getStatusMessage()));
            }
        }

        @Override
        public void onDisconnected(String id) {
            emit("disconnected", id);
        }
    };
}
